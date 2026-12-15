#!/usr/bin/env bash
# radiance engine adapter: renders a radiance.yaml from the recipe keys and
# builds the `radiance --config` command (bare or container).

ENGINE_DEFAULT_IMAGE=${LOCK_IMAGE:-ghcr.io/opengfx1030/radiance:gfx1030}

yaml_quote() {
    local s=$1
    s=${s//\\/\\\\}
    s=${s//\"/\\\"}
    printf '"%s"' "$s"
}

yaml_bool() {
    local key=$1 value=${!1:-}
    [[ -z $value ]] && return 1
    case ${value,,} in
        1 | true | on | yes) printf 'true' ;;
        0 | false | off | no) printf 'false' ;;
        *) die "$key must be a boolean (1/0/true/false), got '$value'" ;;
    esac
}

render_radiance_yaml() {
    printf 'server:\n'
    printf '  host: %s\n' "$(yaml_quote "$HOST")"
    printf '  port: %s\n' "$PORT"
    [[ -n ${SERVER_LOG:-} ]] && printf '  log: %s\n' "$(yaml_quote "$SERVER_LOG")"
    [[ -n ${KERNELS:-} ]] && printf '  kernels: %s\n' "$(yaml_quote "$KERNELS")"
    [[ -n ${DOWNLOAD_DIR:-} ]] && printf '  download-dir: %s\n' "$(yaml_quote "$DOWNLOAD_DIR")"
    [[ -n ${API_KEY_ENV:-} ]] && printf '  api-key-env: %s\n' "$(yaml_quote "$API_KEY_ENV")"

    if [[ -n ${CARDS:-} ]]; then
        local cards="" c
        for c in ${CARDS//,/ }; do cards+="${cards:+, }$c"; done
        printf 'cards: [%s]\n' "$cards"
    fi

    if [[ -n ${HOST_MIB:-} || -n ${GPU_HEADROOM_MIB:-} || -n ${GPU_MEMORY_MIB:-} || \
        -n ${HOST_HEADROOM_MIB:-} || -n ${QUEUE_RESERVE:-} || -n ${PINNED_NUMA_NODE:-} ]]; then
        printf 'memory:\n'
        [[ -n ${HOST_MIB:-} ]] && printf '  host-mib: %s\n' "$HOST_MIB"
        [[ -n ${GPU_HEADROOM_MIB:-} ]] && printf '  gpu-headroom-mib: %s\n' "$GPU_HEADROOM_MIB"
        [[ -n ${GPU_MEMORY_MIB:-} ]] && printf '  gpu-memory-mib: %s\n' "$GPU_MEMORY_MIB"
        [[ -n ${HOST_HEADROOM_MIB:-} ]] && printf '  host-headroom-mib: %s\n' "$HOST_HEADROOM_MIB"
        [[ -n ${QUEUE_RESERVE:-} ]] && printf '  queue-reserve: %s\n' "$QUEUE_RESERVE"
        [[ -n ${PINNED_NUMA_NODE:-} ]] && printf '  pinned-numa-node: %s\n' "$PINNED_NUMA_NODE"
    fi

    if [[ -n ${MAX_IN_FLIGHT:-} || -n ${SWAP_HOLD:-} || -n ${LOAD_TIMEOUT:-} || \
        -n ${DRAIN_TIMEOUT:-} || -n ${WARM_UP:-} ]]; then
        printf 'scheduler:\n'
        [[ -n ${MAX_IN_FLIGHT:-} ]] && printf '  max-in-flight: %s\n' "$MAX_IN_FLIGHT"
        [[ -n ${SWAP_HOLD:-} ]] && printf '  swap-hold: %s\n' "$SWAP_HOLD"
        [[ -n ${LOAD_TIMEOUT:-} ]] && printf '  load-timeout: %s\n' "$LOAD_TIMEOUT"
        [[ -n ${DRAIN_TIMEOUT:-} ]] && printf '  drain-timeout: %s\n' "$DRAIN_TIMEOUT"
        [[ -n ${WARM_UP:-} ]] && printf '  warm-up: %s\n' "$(yaml_bool WARM_UP)"
    fi

    printf 'models:\n'
    printf '  %s:\n' "$SERVED_NAME"
    printf '    model: %s\n' "$(yaml_quote "$MODEL")"
    printf '    tp: %s\n' "$TP"
    [[ -n ${MAXLEN:-} ]] && printf '    max-model-len: %s\n' "$MAXLEN"
    [[ -n ${SEQS:-} ]] && printf '    max-num-seqs: %s\n' "$SEQS"
    [[ -n ${MAXBAT:-} ]] && printf '    max-num-batched-tokens: %s\n' "$MAXBAT"
    [[ -n ${KV_DTYPE:-} ]] && printf '    kv-cache-dtype: %s\n' "$KV_DTYPE"
    [[ -n ${STATE_DTYPE:-} ]] && printf '    state-cache-dtype: %s\n' "$STATE_DTYPE"
    [[ -n ${CHECKPOINT_DTYPE:-} ]] && printf '    checkpoint-dtype: %s\n' "$CHECKPOINT_DTYPE"
    [[ -n ${TP_WIRE:-} ]] && printf '    tp-wire: %s\n' "$TP_WIRE"
    [[ -n ${PLACEMENT:-} ]] && printf '    placement: %s\n' "$PLACEMENT"
    [[ -n ${HOST_POOL_MIB:-} ]] && printf '    host-pool-mib: %s\n' "$HOST_POOL_MIB"
    [[ -n ${VISION_TOWER:-} ]] && printf '    vision-tower-placement: %s\n' "$VISION_TOWER"
    [[ -n ${NUM_SPEC:-} ]] && printf '    num-speculative-tokens: %s\n' "$NUM_SPEC"
    [[ -n ${DRAFT_WINDOW:-} ]] && printf '    draft-window: %s\n' "$DRAFT_WINDOW"
    [[ -n ${DRAFT_COUPLING:-} ]] && printf '    draft-coupling: %s\n' "$(yaml_bool DRAFT_COUPLING)"
    [[ -n ${DRAFT_DEPTH_LAWLESS:-} ]] && printf '    draft-depth-lawless: %s\n' "$DRAFT_DEPTH_LAWLESS"
    [[ -n ${SPEC_NGRAM:-} ]] && printf '    spec-ngram: %s\n' "$SPEC_NGRAM"
    [[ -n ${SPEC_NGRAM_MAX:-} ]] && printf '    spec-ngram-max: %s\n' "$SPEC_NGRAM_MAX"
    [[ -n ${PREFIX_CACHE_MIB:-} ]] && printf '    prefix-cache-mib: %s\n' "$PREFIX_CACHE_MIB"
    [[ -n ${ROPE_SCALING:-} ]] && printf '    rope-scaling: %s\n' "$(yaml_quote "$ROPE_SCALING")"
    [[ -n ${EXPERT_PROFILE:-} ]] && printf '    expert-profile: %s\n' "$(yaml_quote "$EXPERT_PROFILE")"
    [[ -n ${EXPERT_PIN_TOP:-} ]] && printf '    expert-pin-top: %s\n' "$EXPERT_PIN_TOP"
    [[ -n ${KV_RESIDENT:-} ]] && printf '    kv-resident: %s\n' "$KV_RESIDENT"
    [[ -n ${KV_HOST_TOKENS:-} ]] && printf '    kv-host-tokens: %s\n' "$KV_HOST_TOKENS"
    if [[ -n ${EXTRA_YAML:-} ]]; then
        printf '%s\n' "$EXTRA_YAML" | sed 's/^/    /'
    fi
}

engine_resolve() {
    MODEL=${MODEL:-}
    SERVED_NAME=${SERVED_NAME:-model}
    HOST=${HOST:-127.0.0.1}
    PORT=${PORT:-8000}
    TP=${TP:-1}
    CARDS=${CARDS:-}
    IMAGE=${IMAGE:-$ENGINE_DEFAULT_IMAGE}
    CONFIG_OUT=${CONFIG_OUT:-}
    CHECK=${CHECK:-0}

    [[ -n $MODEL ]] || die 'MODEL=/path/to/model.rad (or an HF checkpoint directory / repo id) is required'
    [[ $PORT =~ ^[0-9]+$ ]] && ((PORT >= 1 && PORT <= 65535)) || die "PORT must be 1..65535 (got '$PORT')"
    case $TP in 1 | 2 | 3 | 4 | 8) ;; *) die "TP must be 1, 2, 3, 4 or 8 for radiance (got '$TP')" ;; esac
    if [[ -n ${KV_DTYPE:-} ]]; then
        case $KV_DTYPE in
            bf16 | i8 | i6r | i4r | fp8) ;;
            *) die "KV_DTYPE must be bf16, i8, i6r, i4r or fp8 for radiance (got '$KV_DTYPE')" ;;
        esac
    fi
    [[ $SERVED_NAME =~ ^[^[:space:]:]+$ ]] ||
        die "SERVED_NAME must be a YAML model id without spaces or colons (got '$SERVED_NAME')"

    if [[ -n $CARDS ]]; then
        read -r -a card_arr <<<"${CARDS//,/ }"
        ((${#card_arr[@]})) || die 'CARDS is empty'
        declare -A card_seen=()
        for c in "${card_arr[@]}"; do
            [[ $c =~ ^[0-9]+$ ]] && ((c <= 63)) || die "CARDS holds an invalid card index '$c'"
            [[ -z ${card_seen[$c]:-} ]] || die "CARDS lists card $c twice"
            card_seen[$c]=1
        done
        ((${#card_arr[@]} >= TP)) || die "CARDS lists ${#card_arr[@]} cards but TP is $TP"
    fi

    if [[ $rd_mode == docker ]]; then
        unset LD_LIBRARY_PATH PYTHONPATH
    fi

    # Config file path: deterministic per recipe unless CONFIG_OUT is given.
    if [[ -n $CONFIG_OUT ]]; then
        yaml_cfg=$CONFIG_OUT
    else
        tag=${RECIPE_REL#recipes/$ENGINE/}
        tag=${tag%.env}
        tag=${tag//\//_}
        yaml_cfg=$RD_CACHE_DIR/radiance/$tag.yaml
    fi
    if [[ $yaml_cfg != /* ]]; then
        yaml_cfg=$PWD/$yaml_cfg
    fi

    if ((rd_print == 0)); then
        if [[ $MODEL == /* && ! -e $MODEL ]]; then
            die "MODEL=$MODEL does not exist"
        fi
        mkdir -p "$(dirname "$yaml_cfg")"
        tmp_cfg=$yaml_cfg.tmp.$$
        render_radiance_yaml >"$tmp_cfg"
        mv -f "$tmp_cfg" "$yaml_cfg"
    fi

    if [[ $rd_mode == bare ]]; then
        radiance_bin=${RADIANCE_BIN:-}
        if [[ -z $radiance_bin ]]; then
            if [[ -n ${RADIANCE_TREE:-} ]]; then
                radiance_bin=$RADIANCE_TREE/build/bin/radiance
                export RADIANCE_HOME=${RADIANCE_HOME:-$RADIANCE_TREE/build/radiance_home}
            else
                radiance_bin=radiance
            fi
        fi
        if ((rd_print == 0)); then
            if [[ $radiance_bin == */* ]]; then
                [[ -x $radiance_bin ]] || die "RADIANCE_BIN=$radiance_bin is not executable"
            else
                command -v "$radiance_bin" >/dev/null 2>&1 ||
                    die "'$radiance_bin' is not on PATH (set RADIANCE_BIN or RADIANCE_TREE)"
            fi
        fi
        run_cmd=("$radiance_bin" --config "$yaml_cfg")
        [[ $CHECK == 1 ]] && run_cmd+=(--check)
    else
        docker_prefix=(
            run --rm --init
            --network host
            --device /dev/kfd --device /dev/dri
            --group-add video --group-add render
            --security-opt seccomp=unconfined
            --ipc host
            --ulimit memlock=-1
        )
        [[ -e $MODEL ]] && docker_prefix+=(-v "$MODEL:$MODEL:ro")
        docker_prefix+=(-v "$yaml_cfg:$yaml_cfg:ro")
        if [[ -n ${DOCKER_ARGS:-} ]]; then
            read -r -a docker_extra <<<"$DOCKER_ARGS"
            docker_prefix+=("${docker_extra[@]}")
        fi
        docker_image=$IMAGE
        docker_cmd=(--config "$yaml_cfg")
        [[ $CHECK == 1 ]] && docker_cmd+=(--check)
    fi

    plan_notes=(
        "served: $SERVED_NAME"
        "cards: ${CARDS:-all} (TP=$TP)"
        "config: $yaml_cfg"
    )
    engine_env_names=(
        RADIANCE_HOME RADIANCE_API_KEY HF_TOKEN HF_HOME HF_HUB_OFFLINE
        TRANSFORMERS_OFFLINE LD_LIBRARY_PATH
    )
}

plan_extra() {
    printf '\n# --- radiance.yaml ---\n'
    render_radiance_yaml
}
