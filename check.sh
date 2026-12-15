#!/usr/bin/env bash
# Offline gate: every recipe resolves in every engine and prints a valid plan.
# No GPU, venv or checkpoint needed (PRINT=1).
set -euo pipefail

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0
count=0

fail() { printf 'FAIL %s\n' "$*"; fail=1; }

# --- engines.lock ----------------------------------------------------------
declare -A lock_ref=() lock_image=()
if [[ ! -f $REPO/engines.lock ]]; then
    fail 'engines.lock is missing'
else
    while IFS=$'\t' read -r engine repo ref image extra; do
        [[ -z $engine || $engine == \#* ]] && continue
        [[ -n $engine && -n $repo && -n $ref && -n $image && -z ${extra:-} ]] ||
            { fail "engines.lock: bad row '$engine'"; continue; }
        [[ -n ${lock_ref[$engine]:-} ]] && { fail "engines.lock: duplicate engine '$engine'"; continue; }
        lock_ref[$engine]=$ref
        lock_image[$engine]=$image
    done <"$REPO/engines.lock"
fi
for adapter in "$REPO"/engines/*.sh; do
    engine=$(basename "$adapter" .sh)
    [[ -n ${lock_ref[$engine]:-} ]] || fail "engines/$engine.sh has no engines.lock entry"
done

# --- every recipe ----------------------------------------------------------
shopt -s nullglob
files=("$REPO"/recipes/*/*/*/*.env)
shopt -u nullglob
((${#files[@]})) || { echo 'FAIL: no recipes found'; exit 1; }

declare -A names=()
for file in "${files[@]}"; do
    rel=${file#"$REPO"/}
    count=$((count + 1))

    IFS=/ read -r -a parts <<<"$rel"
    if ((${#parts[@]} != 5)) || [[ ${parts[0]} != recipes ]]; then
        fail "$rel: expected recipes/<engine>/<family>/<model>/<name>.env"
        continue
    fi
    engine=${parts[1]}
    base=${parts[4]%.env}

    [[ -f $REPO/engines/$engine.sh ]] || { fail "$rel: no engines/$engine.sh"; continue; }
    [[ -n ${lock_ref[$engine]:-} ]] || fail "$rel: engine '$engine' is not in engines.lock"

    case $base in
        [a-z0-9]*)
            [[ $base =~ ^[a-z0-9]+([._-][a-z0-9]+)*$ ]] ||
                fail "$rel: name must be lowercase [a-z0-9._-]"
            ;;
        *) fail "$rel: name must start with a lowercase letter or digit" ;;
    esac
    if [[ -n ${names[$base]:-} ]]; then
        fail "$rel: bare name collides with ${names[$base]}"
    fi
    names[$base]=$rel

    if ! GGUF_DIR=/gguf MODEL=/model PRINT=1 "$REPO/serve.sh" RECIPE="$rel" \
        >"$tmp/$count.bare" 2>"$tmp/$count.err"; then
        fail "$rel: $(tr '\n' ' ' <"$tmp/$count.err")"
        continue
    fi
    bare=$tmp/$count.bare

    case $engine in
        vllm-rdna)
            grep -q -- "--model' '/model'" "$bare" ||
                fail "$rel: plan has no --model"
            ;;
        radiance)
            grep -q '^models:$' "$bare" || fail "$rel: plan has no models:"
            grep -q '    model: "/model"' "$bare" || fail "$rel: plan has no model"
            grep -q -- "'--config'" "$bare" || fail "$rel: plan has no --config"
            ;;
        hix2)
            grep -q -- "'serve' '--model' '/model'" "$bare" ||
                fail "$rel: plan has no serve --model"
            ;;
        *) fail "$rel: unhandled engine '$engine'" ;;
    esac

    if ! GGUF_DIR=/gguf MODEL=/model PRINT=1 "$REPO/serve.sh" RECIPE="$rel" MODE=docker \
        >"$tmp/$count.docker" 2>"$tmp/$count.docker.err"; then
        fail "$rel (docker): $(tr '\n' ' ' <"$tmp/$count.docker.err")"
    else
        if grep -qE "^export (LD_LIBRARY_PATH|PYTHONPATH)=" "$tmp/$count.docker"; then
            fail "$rel (docker): host paths leaked into the plan"
        fi
        grep -q '^docker ' "$tmp/$count.docker" ||
            fail "$rel (docker): no docker command in the plan"
    fi
done

# --- precedence and isolation per engine -----------------------------------
check_port() {
    local engine=$1 recipe=$2 want=$3 got
    if [[ $engine == radiance ]]; then
        got=$(MODEL=/model PRINT=1 "$REPO/serve.sh" RECIPE="$recipe" PORT="$want" 2>&1) &&
            grep -q "^  port: $want$" <<<"$got" ||
            { fail "precedence ($engine): expected YAML port $want"; return; }
        return 0
    fi
    got=$(MODEL=/model PRINT=1 "$REPO/serve.sh" RECIPE="$recipe" PORT="$want" 2>&1) &&
        grep -q -- "'--port' '$want'" <<<"$got" ||
        { fail "precedence ($engine): expected --port $want"; return; }
}

check_precedence() {
    local engine=$1 recipe=$2 plan
    plan=$(MODEL=/model PORT=1999 PRINT=1 "$REPO/serve.sh" RECIPE="$recipe" 2>&1) || plan=""
    if [[ $engine == radiance ]]; then
        grep -q '^  port: 1999$' <<<"$plan" ||
            fail "precedence ($engine): caller PORT did not beat the recipe"
    else
        grep -q -- "'--port' '1999'" <<<"$plan" ||
            fail "precedence ($engine): caller PORT did not beat the recipe"
    fi
    plan=$(MODEL=/model PORT=1999 PRINT=1 "$REPO/serve.sh" RECIPE="$recipe" PORT=2000 2>&1) || plan=""
    if [[ $engine == radiance ]]; then
        grep -q '^  port: 2000$' <<<"$plan" ||
            fail "precedence ($engine): trailing PORT= did not beat the caller"
    else
        grep -q -- "'--port' '2000'" <<<"$plan" ||
            fail "precedence ($engine): trailing PORT= did not beat the caller"
    fi
    check_port "$engine" "$recipe" 2001
}

check_precedence vllm-rdna vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp0
check_precedence radiance radiance/qwen4exp/Qwen3.8-Flash-Next/iqr-v4_tp4
check_precedence hix2 hix2/qwen4exp/Qwen3.8-Flash-Next/hi2pack-3.9bpw_tp4

# An unrelated caller variable must never reach a plan.
for probe in vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp0 \
    radiance/qwen4exp/Qwen3.8-Flash-Next/iqr-v4_tp4 \
    hix2/qwen4exp/Qwen3.8-Flash-Next/hi2pack-3.9bpw_tp4; do
    plan=$(UNRELATED_SECRET=supersecret MODEL=/model PRINT=1 "$REPO/serve.sh" RECIPE="$probe" 2>&1) || plan=""
    if grep -q 'supersecret' <<<"$plan"; then
        fail "isolation: unrelated env leaked into $probe"
    fi
done

# --- README index must list exactly the recipes on disk --------------------
mapfile -t indexed < <(awk '{ if (substr($0,1,2) != "| ") next
    n = index($0, "\140"); if (!n) next
    rest = substr($0, n + 1); m = index(rest, "\140"); if (!m) next
    p = substr(rest, 1, m - 1); if (p ~ /\//) print p }' "$REPO/README.md")
if ((${#indexed[@]} != count)); then
    fail "README index lists ${#indexed[@]} recipes, $count on disk"
fi
for rel in "${indexed[@]}"; do
    [[ -f $REPO/recipes/$rel.env ]] || fail "README index cites missing recipes/$rel.env"
done

printf '%d recipes checked, %s\n' "$count" "$([[ $fail == 0 ]] && echo PASS || echo FAIL)"
exit "$fail"
