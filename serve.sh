#!/usr/bin/env bash
# Resolve a serving recipe and launch it (bare metal or container).
#
#   ./serve.sh RECIPE=<recipe> [MODE=bare|docker] [PRINT=1] [KEY=value ...]
#   ./serve.sh --list
#
# A recipe is a flat, data-only KEY=VALUE file under recipes/<engine>/ (no
# shell syntax, no source, no expansion). Engine arguments live beside it in
# the engine's own format: <name>.yaml for vllm-rdna and radiance, <name>.args
# for hix2. Precedence, lowest to highest:
#   recipe < caller environment < trailing KEY=value arguments.
#
# The engine is taken from the recipe path: recipes/<engine>/...
# Each engine lives in engines/<engine>.sh and turns the resolved keys into a
# command and rendered engine config.
set -euo pipefail

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
export RD_REPO=$REPO
RD_CACHE_DIR=${RECIPES_CACHE:-${XDG_CACHE_HOME:-$HOME/.cache}/recipes}

die() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

usage() {
    cat >&2 <<'EOF'
usage: ./serve.sh RECIPE=<recipe> [MODE=bare|docker] [PRINT=1] [KEY=value ...]
       ./serve.sh --list [FILTER]

  RECIPE    recipes/<engine>/<family>/<model>/<name>.env, or a unique bare
            recipe name such as awq-w4a16_tp4_mtp2
            (<name>.yaml / <name>.args beside it holds engine arguments)
  MODE      bare (default) or docker
  PRINT=1   print the resolved plan (environment, config, exact argv) and exit
  --list    list recipes on disk (optional substring FILTER)
  KEY=value override a recipe key (highest precedence)
  --help    this text

  engines:  vllm-rdna, radiance, hix2
  pins:     engines.lock (validated engine revision and default image per engine)

  bare:     vllm-rdna  VLLM_TREE=... VENV=... MODEL=...
            radiance   RADIANCE_TREE=... (or RADIANCE_BIN on PATH) MODEL=...
            hix2       HIX2_TREE=... (or HIX2_BIN on PATH) MODEL=...
  docker:   MODEL=... IMAGE=... (default image from engines.lock)
EOF
}

recipe=""
print=${PRINT:-0}
mode=${MODE:-bare}
list=0
list_filter=""
declare -a overrides=()
for arg in "$@"; do
    case $arg in
        RECIPE=*) recipe=${arg#RECIPE=} ;;
        MODE=*) mode=${arg#MODE=} ;;
        PRINT=1 | --dry-run | -n) print=1 ;;
        PRINT=0) print=0 ;;
        --list | -l) list=1 ;;
        --list=*) list=1; list_filter=${arg#--list=} ;;
        -h | --help) usage; exit 0 ;;
        -*) usage; die "unknown option '$arg'" ;;
        *=*) overrides+=("$arg") ;;
        *)
            if ((list)); then
                list_filter=$arg
            else
                [[ -z $recipe ]] || { usage; die "unexpected argument '$arg'"; }
                recipe=$arg
            fi
            ;;
    esac
done

if ((list)); then
    while IFS= read -r file; do
        rel=${file#"$REPO"/}
        rel=${rel%.env}
        [[ -z $list_filter || $rel == *"$list_filter"* ]] || continue
        desc=$(sed -n '1s/^#[[:space:]]*//p' "$file")
        printf '%-78s %s\n' "$rel" "$desc"
    done < <(find "$REPO/recipes" -type f -name '*.env' | sort)
    exit 0
fi

[[ -n $recipe ]] || { usage; die 'RECIPE=<recipe> is required'; }
case $print in 0 | 1) ;; *) die 'PRINT must be 1 or 0' ;; esac
case $mode in bare | docker) ;; *) die 'MODE must be bare or docker' ;; esac

# --- resolve the recipe ----------------------------------------------------
recipe_file=""
for cand in "$recipe" "$REPO/$recipe" "$REPO/recipes/$recipe" \
    "$REPO/${recipe%.env}.env" "$REPO/recipes/${recipe%.env}.env"; do
    if [[ -f $cand ]]; then
        recipe_file=$cand
        break
    fi
done
if [[ -z $recipe_file ]]; then
    [[ $recipe == */* ]] && die "no such recipe: $recipe"
    mapfile -t hits < <(find "$REPO/recipes" -type f -name "${recipe%.env}.env" | sort)
    case ${#hits[@]} in
        1) recipe_file=${hits[0]} ;;
        0) die "unknown recipe '$recipe' (no match under $REPO/recipes)" ;;
        *)
            printf 'ERROR: recipe name "%s" is ambiguous:\n' "$recipe" >&2
            printf '  %s\n' "${hits[@]}" >&2
            exit 1
            ;;
    esac
fi
[[ -f $recipe_file ]] || die "no such recipe: $recipe"
recipe_file=$(cd "$(dirname "$recipe_file")" && pwd)/$(basename "$recipe_file")
case $recipe_file in
    "$REPO"/recipes/*.env) ;;
    *) die "recipe must live under $REPO/recipes (got $recipe_file)" ;;
esac

RECIPE_REL=${recipe_file#"$REPO"/}
engine_path=${RECIPE_REL#recipes/}
ENGINE=${engine_path%%/*}
[[ -n $ENGINE && $ENGINE != "$engine_path" ]] ||
    die "recipe must live under recipes/<engine>/ (got $RECIPE_REL)"
adapter=$REPO/engines/$ENGINE.sh
[[ -f $adapter ]] || die "unknown engine '$ENGINE' (no engines/$ENGINE.sh)"

# --- engine pin from engines.lock ------------------------------------------
LOCK_REPO=""
LOCK_REF=""
LOCK_IMAGE=""
if [[ -f $REPO/engines.lock ]]; then
    lock_line=$(awk -F'\t' -v e="$ENGINE" '!/^#/ && NF >= 4 && $1 == e { print $2 "\t" $3 "\t" $4; exit }' "$REPO/engines.lock" || true)
    if [[ -n $lock_line ]]; then
        IFS=$'\t' read -r LOCK_REPO LOCK_REF LOCK_IMAGE <<<"$lock_line"
    fi
fi

# --- read the recipe as data (no shell evaluation) -------------------------
declare -a keys=()
declare -A manifest_val=() manifest_seen=()
line_no=0
while IFS= read -r line || [[ -n $line ]]; do
    line_no=$((line_no + 1))
    line=${line%$'\r'}
    [[ $line =~ ^[[:space:]]*$ || $line =~ ^[[:space:]]*# ]] && continue
    [[ $line =~ ^[[:space:]]*([A-Za-z_][A-Za-z0-9_]*)=(.*)$ ]] ||
        die "$RECIPE_REL:$line_no: expected KEY=VALUE, got: $line"
    key=${BASH_REMATCH[1]}
    value=${BASH_REMATCH[2]}
    if [[ $value =~ ^\"(.*)\"$ ]]; then
        value=${BASH_REMATCH[1]}
        value=${value//\\\"/\"}
    elif [[ $value =~ ^\'(.*)\'$ ]]; then
        value=${BASH_REMATCH[1]}
    fi
    if [[ $value == *'`'* || $value == *'$('* ]]; then
        die "$RECIPE_REL:$line_no: shell syntax is not allowed in a recipe"
    fi
    manifest_val[$key]=$value
    if [[ -z ${manifest_seen[$key]:-} ]]; then
        manifest_seen[$key]=1
        keys+=("$key")
    fi
done <"$recipe_file"

# Caller environment wins over recipe values; trailing KEY=value wins over both.
declare -A saved=()
for key in "${keys[@]}"; do
    if [[ -v $key ]]; then saved[$key]=${!key}; fi
done
for key in "${keys[@]}"; do printf -v "$key" '%s' "${manifest_val[$key]}"; done
for key in "${!saved[@]}"; do printf -v "$key" '%s' "${saved[$key]}"; done
for ov in "${overrides[@]}"; do
    name=${ov%%=*}
    value=${ov#*=}
    [[ $name =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || die "bad override '$ov' (expected KEY=value)"
    printf -v "$name" '%s' "$value"
    [[ -n ${manifest_seen[$name]:-} ]] || keys+=("$name")
done

# --- rendered engine configs ------------------------------------------------
RD_RECIPE_FILE=$recipe_file
RD_RECIPE_DIR=$(dirname "$recipe_file")
RD_RECIPE_STEM=$(basename "$recipe_file" .env)
export RECIPE_REL ENGINE

# Substitute ${KEY} / ${KEY:-default} in an engine config template. Lookup is
# the resolved recipe/caller environment (no shell evaluation).
rd_expand_text() {
    local rest=$1 out="" prefix token name default val
    while [[ $rest == *'${'* ]]; do
        prefix=${rest%%'${'*}
        out+=$prefix
        rest=${rest#*'${'}
        [[ $rest == *'}'* ]] || die "unterminated \${...} in template"
        token=${rest%%'}'*}
        rest=${rest#*'}'}
        [[ $token =~ ^([A-Za-z_][A-Za-z0-9_]*)(:-([^}]*))?$ ]] ||
            die "bad template token \${$token}"
        name=${BASH_REMATCH[1]}
        default=${BASH_REMATCH[3]-}
        if [[ -v $name ]]; then
            val=${!name}
            if [[ $token == *':-'* && -z $val ]]; then val=$default; fi
        elif [[ $token == *':-'* ]]; then
            val=$default
        else
            die "template variable $name is not set (use \${$name:-default} if optional)"
        fi
        out+=$val
    done
    printf '%s%s' "$out" "$rest"
}

rd_render_file() {
    local src=$1 dst=$2 text
    text=$(<"$src")
    text=$(rd_expand_text "$text")
    mkdir -p "$(dirname "$dst")"
    local tmp=$dst.tmp.$$
    printf '%s\n' "$text" >"$tmp"
    mv -f "$tmp" "$dst"
}

# --- export the environment knobs only ------------------------------------
is_env_name() {
    case $1 in
        RDNA_AR | TUNABLEOP) return 1 ;;
    esac
    case $1 in
        VLLM_* | NCCL_* | RCCL_* | HSA_* | TORCH_* | PYTORCH_* | OMP_* | PYTHON* | \
            TOKENIZERS_* | FLASH_* | HIP_* | ROCM_* | RDNA_* | GPU_* | TRITON_* | \
            HF_* | TRANSFORMERS_* | TUNABLEOP* | TUNEOP_* | ROCPROFILER_* | \
            HIX2_* | RADIANCE_* | LD_LIBRARY_PATH)
            return 0
            ;;
    esac
    return 1
}

for key in "${keys[@]}"; do
    if is_env_name "$key" && [[ -v $key ]]; then
        export "${key?}"
    fi
done

# --- resolve through the engine adapter ------------------------------------
rd_print=$print
rd_mode=$mode
declare -a engine_env_names=()
declare -a plan_notes=()
declare -a run_cmd=()
declare -a docker_prefix=()
declare -a docker_cmd=()
docker_image=""
RUN_CWD=""
# shellcheck disable=SC1090
source "$adapter"
engine_resolve

env_names() {
    {
        printf '%s\n' "${engine_env_names[@]}"
        printf '%s\n' "${keys[@]}"
    } | while IFS= read -r name; do
        [[ -n $name ]] || continue
        is_env_name "$name" || continue
        [[ -v $name ]] && printf '%s\n' "$name"
    done | sort -u
}

quote() {
    local s=$1
    s=${s//\'/\'\\\'\'}
    printf "'%s'" "$s"
}

if ((rd_print)); then
    printf '# recipe:    %s\n' "$RECIPE_REL"
    printf '# engine:    %s%s\n' "$ENGINE" "${LOCK_REF:+ @ $LOCK_REF}"
    printf '# mode:      %s\n' "$rd_mode"
    for note in "${plan_notes[@]}"; do
        [[ -n $note ]] && printf '# %s\n' "$note"
    done
    printf '\n# --- environment ---\n'
    while IFS= read -r name; do
        value=${!name}
        [[ $name == HF_TOKEN ]] && value='<redacted>'
        printf 'export %s=%s\n' "$name" "$(quote "$value")"
    done < <(env_names)
    if declare -F plan_extra >/dev/null; then
        plan_extra
    fi
    printf '\n# --- command ---\n'
    if [[ $rd_mode == docker ]]; then
        printf 'docker'
        for arg in "${docker_prefix[@]}"; do printf ' %s' "$(quote "$arg")"; done
        declare -a docker_env=()
        while IFS= read -r name; do
            docker_env+=(-e "$name=${!name}")
        done < <(env_names)
        for arg in "${docker_env[@]}"; do printf ' %s' "$(quote "$arg")"; done
        printf ' %s' "$(quote "$docker_image")"
        for arg in "${docker_cmd[@]}"; do printf ' %s' "$(quote "$arg")"; done
        printf '\n'
    else
        for arg in "${run_cmd[@]}"; do printf ' %s' "$(quote "$arg")"; done
        printf '\n'
    fi
    exit 0
fi

# --- run -------------------------------------------------------------------
if [[ $rd_mode == bare ]]; then
    if [[ -n ${RUN_CWD:-} ]]; then
        mkdir -p "$RUN_CWD"
        cd "$RUN_CWD"
    fi
    if [[ -n ${LAUNCH_WRAPPER:-} ]]; then
        # shellcheck disable=SC2086 # a wrapper is a command line, e.g. "rocprofv3 ... --"
        exec $LAUNCH_WRAPPER "${run_cmd[@]}"
    fi
    exec "${run_cmd[@]}"
fi

declare -a docker_args=("${docker_prefix[@]}")
while IFS= read -r name; do
    docker_args+=(-e "$name=${!name}")
done < <(env_names)
docker_args+=("$docker_image" "${docker_cmd[@]}")
exec docker "${docker_args[@]}"
