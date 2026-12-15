#!/usr/bin/env bash
# radiance engine adapter: renders the recipe's native radiance.yaml and runs
# `radiance --config <rendered>` (bare or container).

ENGINE_DEFAULT_IMAGE=${LOCK_IMAGE:-ghcr.io/opengfx1030/radiance:gfx1030}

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

    [[ $rd_mode == docker ]] && unset LD_LIBRARY_PATH PYTHONPATH || true

    template=$RD_RECIPE_DIR/${RD_RECIPE_STEM}.yaml
    [[ -f $template ]] || die "missing engine config $template"
    rendered_yaml=$(rd_expand_text "$(<"$template")")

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
        rd_render_file "$template" "$yaml_cfg"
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
    printf '\n# --- radiance.yaml (rendered) ---\n%s\n' "$rendered_yaml"
}
