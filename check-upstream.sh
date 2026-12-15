#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
#
# Compare every local vllm-rdna recipe with the fork launcher's own plan.
#
# ./check-upstream.sh [REF]          fetch REF from opengfx1030/vllm-rdna
# ./check-upstream.sh --tree PATH    use a local vllm-rdna checkout
#
# For every pair in upstream.map the fork's serve_rdna.sh and this repo's
# serve.sh resolve the recipe with PRINT=1; the argv and the environment the
# recipe sets must be identical. Unmapped upstream recipes, stale map entries
# and plan drift exit non-zero.
# Without REF, uses the vllm-rdna commit pinned in engines.lock.
# Dependencies: bash, coreutils, awk, sed, curl (only for remote REF).
set -euo pipefail

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
MAP=$REPO/upstream.map
LOCK_REF=""
if [[ -f $REPO/engines.lock ]]; then
    LOCK_REF=$(awk -F'\t' '$1 == "vllm-rdna" { print $3; exit }' "$REPO/engines.lock" || true)
fi
REF=${LOCK_REF#*@}
[[ -n $REF ]] || REF=rdna_extras
TREE=

usage() {
    sed -n '3,14p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}
while (($#)); do
    case $1 in
        --tree)
            TREE=${2:?--tree needs a path}
            shift 2
            ;;
        -h | --help)
            usage
            exit 0
            ;;
        -*)
            printf 'unknown option: %s\n' "$1" >&2
            exit 2
            ;;
        *)
            REF=$1
            shift
            ;;
    esac
done

[[ -f $MAP ]] || {
    printf 'missing %s\n' "$MAP" >&2
    exit 2
}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

if [[ -n $TREE ]]; then
    [[ -f $TREE/tools/rdna/serve_rdna.sh && -d $TREE/tools/rdna/recipes ]] || {
        printf '%s does not look like a vllm-rdna checkout\n' "$TREE" >&2
        exit 2
    }
    up_launcher=$TREE/tools/rdna/serve_rdna.sh
    up_recipes=$TREE/tools/rdna/recipes
    helper=$TREE
    label=$TREE
else
    command -v curl >/dev/null || {
        printf 'curl is required to fetch recipes\n' >&2
        exit 2
    }
    base="https://raw.githubusercontent.com/opengfx1030/vllm-rdna/$REF"
    root=$work/tree
    mkdir -p "$root/tools/rdna/recipes" "$root/tools/rdna2_028" "$root/tunableop" "$root/tuned-moe"
    fetch() {
        curl -fsSL "$base/$1" -o "$2" || {
            printf 'fetch failed: %s\n' "$1" >&2
            exit 2
        }
    }
    fetch tools/rdna/serve_rdna.sh "$root/tools/rdna/serve_rdna.sh"
    fetch tools/rdna/rdna_launcher_common.sh "$root/tools/rdna/rdna_launcher_common.sh"
    fetch tools/rdna2_028/tunableop_env.sh "$root/tools/rdna2_028/tunableop_env.sh"
    fetch tunableop/profiles.json "$root/tunableop/profiles.json"
    curl -fsSL "https://api.github.com/repos/opengfx1030/vllm-rdna/contents/tools/rdna/recipes?ref=$REF" |
        sed -n 's/.*"name": *"\([^"]*\.env\)".*/\1/p' | LC_ALL=C sort >"$work/names"
    [[ -s $work/names ]] || {
        printf 'no recipes listed for %s\n' "$REF" >&2
        exit 2
    }
    while IFS= read -r name; do
        [[ -n $name ]] && fetch "tools/rdna/recipes/$name" "$root/tools/rdna/recipes/$name"
    done <"$work/names"
    up_launcher=$root/tools/rdna/serve_rdna.sh
    up_recipes=$root/tools/rdna/recipes
    helper=$root
    sha=$(curl -fsSL "https://api.github.com/repos/opengfx1030/vllm-rdna/commits/$REF" 2>/dev/null |
        sed -n 's/.*"sha": *"\([0-9a-f]\{40\}\)".*/\1/p' | head -n 1 || true)
    if [[ -n $sha && ${REF:0:10} == "${sha:0:10}" ]]; then
        label=$REF
    else
        label="$REF${sha:+@${sha:0:10}}"
    fi
fi

# Plan files: stdout in $2, exports in $3, NUL-separated argv in $4.
run_plan() {
    local launcher=$1 recipe=$2 out=$3
    env -i PATH="$PATH" HOME="$HOME" MODEL=/model GGUF_DIR=/gguf PRINT=1 \
        VENV=/opt/venv VLLM_TREE="$helper" bash "$launcher" "RECIPE=$recipe" \
        >"$out" 2>"$out.err"
}

parse_plan() {
    local file=$1 env_out=$2 args_out=$3
    local line cmdline
    : >"$env_out"
    : >"$args_out"
    local found=0
    while IFS= read -r line; do
        case $line in
            'export '*) printf '%s\n' "${line#export }" >>"$env_out" ;;
            '# --- command ---')
                IFS= read -r cmdline || true
                found=1
                break
                ;;
        esac
    done <"$file"
    if ((found == 0)); then
        printf 'no plan printed\n' >&2
        return 1
    fi
    local -a args=()
    # Both launchers print every argv token via the same single-quote shell
    # quoting (`'\''` for an embedded quote), so shell parsing is exact.
    eval "args=($cmdline)"
    printf '%s\0' "${args[@]}" >"$args_out"
}

filter_env() {
    awk -F= '
        BEGIN {
            n = split("LD_LIBRARY_PATH PYTHONPATH VLLM_CACHE_ROOT TRITON_CACHE_DIR \
                TORCHINDUCTOR_CACHE_DIR TORCH_EXTENSIONS_DIR \
                PYTORCH_TUNABLEOP_FILENAME VLLM_TUNED_CONFIG_FOLDER HF_TOKEN \
                VLLM_RUST_FRONTEND_PATH VLLM_USE_AOT_COMPILE", skip, " ")
            for (i = 1; i <= n; i++) skipped[skip[i]] = 1
        }
        !($1 in skipped) { print }
    ' "$1" | LC_ALL=C sort
}

fail=0
checked=0
declare -A mapping=()

while IFS=$'\t' read -r name rel rest; do
    [[ -z $name || $name == \#* ]] && continue
    [[ -n $rel && -z ${rest:-} ]] || {
        printf 'bad upstream.map line: %s\n' "$name" >&2
        exit 2
    }
    mapping[$name]=$rel
    if [[ ! -f $REPO/recipes/$rel.env ]]; then
        printf 'STALE map entry %s -> recipes/%s.env\n' "$name" "$rel"
        fail=1
    fi
done <"$MAP"

mapfile -t upstream < <(
    for f in "$up_recipes"/*.env; do
        [[ -f $f ]] && basename "$f" .env
    done | LC_ALL=C sort
)

for name in "${upstream[@]}"; do
    if [[ -z ${mapping[$name]:-} ]]; then
        printf 'UNMAPPED upstream recipe %s\n' "$name"
        fail=1
    fi
done
for name in "${!mapping[@]}"; do
    found=0
    for up_name in "${upstream[@]}"; do
        [[ $up_name == "$name" ]] && { found=1; break; }
    done
    ((found)) || {
        printf 'MISSING upstream recipe %s (mapped)\n' "$name"
        fail=1
    }
done

for name in "${upstream[@]}"; do
    rel=${mapping[$name]:-}
    [[ -n $rel ]] || continue

    up_out=$work/up.out
    our_out=$work/our.out
    if ! run_plan "$up_launcher" "$name" "$up_out" ||
        ! run_plan "$REPO/serve.sh" "$rel" "$our_out"; then
        printf 'FAIL %s\n' "$rel"
        if [[ ! -s $up_out ]]; then
            tail -n 1 "$up_out.err" 2>/dev/null | sed 's/^/  /'
        fi
        if [[ ! -s $our_out ]]; then
            tail -n 1 "$our_out.err" 2>/dev/null | sed 's/^/  /'
        fi
        fail=1
        continue
    fi

    up_env=$work/up.env
    our_env=$work/our.env
    up_args=$work/up.args
    our_args=$work/our.args
    parse_plan "$up_out" "$up_env" "$up_args" || {
        printf 'FAIL %s (fork plan)\n' "$rel"
        fail=1
        continue
    }
    parse_plan "$our_out" "$our_env" "$our_args" || {
        printf 'FAIL %s (local plan)\n' "$rel"
        fail=1
        continue
    }
    checked=$((checked + 1))

    if ! cmp -s "$up_args" "$our_args"; then
        printf 'ARGV %s\n' "$rel"
        mapfile -d '' -t up_argv <"$up_args"
        mapfile -d '' -t our_argv <"$our_args"
        diff -u <(printf '%s\n' "${up_argv[@]}") <(printf '%s\n' "${our_argv[@]}") |
            sed 's/^/  /' || true
        fail=1
    fi

    declare -A our_env_map=()
    while IFS= read -r line; do
        our_env_map[${line%%=*}]=${line#*=}
    done < <(filter_env "$our_env")
    env_diff=""
    while IFS= read -r line; do
        key=${line%%=*}
        value=${line#*=}
        have=${our_env_map[$key]+x}
        if [[ -z $have || ${our_env_map[$key]} != "$value" ]]; then
            env_diff+="  $key: fork=$value ours=${our_env_map[$key]:-<unset>}"$'\n'
        fi
    done < <(filter_env "$up_env")
    if [[ -n $env_diff ]]; then
        printf 'ENV %s\n' "$rel"
        printf '%s' "$env_diff"
        fail=1
    fi
done

printf '%s: %d/%d mapped recipes, %d upstream names covered\n' \
    "$label" "$checked" "${#upstream[@]}" \
    "$((${#upstream[@]} - $(for n in "${upstream[@]}"; do [[ -z ${mapping[$n]:-} ]] && echo x; done | wc -l)))"
if ((fail)); then
    printf 'DRIFT\n'
    exit 1
fi
printf 'PLANS MATCH\n'
