#!/usr/bin/env bash
# hix2 engine adapter: expands the recipe's native argv file (one argument per
# line) and runs `hix2` (bare or container).

ENGINE_DEFAULT_IMAGE=${LOCK_IMAGE:-ghcr.io/blivioniag/hix2:latest}

engine_resolve() {
    MODEL=${MODEL:-}
    HOST=${HOST:-127.0.0.1}
    PORT=${PORT:-8000}
    GPUS=${GPUS:-${HIX2_GPUS:-0}}
    TP=${TP:-}
    SPILL_DIR=${SPILL_DIR:-}
    IMAGE=${IMAGE:-$ENGINE_DEFAULT_IMAGE}

    [[ -n $MODEL ]] || die 'MODEL=/path/to/model.hix2pack (or checkpoint dir / HuggingFace repo id) is required'
    [[ $PORT =~ ^[0-9]+$ ]] && ((PORT >= 1 && PORT <= 65535)) ||
        die "PORT must be 1..65535 (got '$PORT')"

    gpu_csv=${GPUS// /}
    IFS=',' read -r -a gpu_arr <<<"$gpu_csv"
    ((${#gpu_arr[@]} >= 1 && ${#gpu_arr[@]} <= 8)) ||
        die "GPUS must list 1..8 GPU indices (got '$GPUS')"
    for g in "${gpu_arr[@]}"; do
        [[ $g =~ ^[0-9]+$ ]] || die "GPUS holds a non-numeric index '$g'"
    done
    gpu_count=${#gpu_arr[@]}
    if [[ -n $TP && $TP != "$gpu_count" ]]; then
        die "TP=$TP does not match the $gpu_count GPUs in GPUS='$GPUS' (hix2 TP is the --gpus list)"
    fi
    TP=$gpu_count

    args_file=$RD_RECIPE_DIR/${RD_RECIPE_STEM}.args
    [[ -f $args_file ]] || die "missing engine args $args_file"
    rendered_args=$(rd_expand_text "$(<"$args_file")")
    hargs=()
    while IFS= read -r arg; do
        arg=${arg%$'\r'}
        [[ -z $arg || $arg =~ ^[[:space:]]*# ]] && continue
        hargs+=("$arg")
    done <<<"$rendered_args"
    ((${#hargs[@]})) || die "empty args file $args_file"

    if [[ $rd_mode == bare ]]; then
        hix2_bin=${HIX2_BIN:-}
        if [[ -z $hix2_bin ]]; then
            if [[ -n ${HIX2_TREE:-} ]]; then
                hix2_bin=$HIX2_TREE/zig-out/bin/hix2
            else
                hix2_bin=hix2
            fi
        fi
        if ((rd_print == 0)); then
            if [[ $MODEL == /* && ! -e $MODEL ]]; then
                die "MODEL=$MODEL does not exist"
            fi
            if [[ $hix2_bin == */* ]]; then
                [[ -x $hix2_bin ]] || die "HIX2_BIN=$hix2_bin is not executable"
            else
                command -v "$hix2_bin" >/dev/null 2>&1 ||
                    die "'$hix2_bin' is not on PATH (set HIX2_BIN or HIX2_TREE)"
            fi
        fi
        run_cmd=("$hix2_bin" "${hargs[@]}")
        [[ -n ${HIX2_TREE:-} ]] && RUN_CWD=${RUN_CWD:-$HIX2_TREE}
        engine_env_names=(
            HF_TOKEN HF_HOME HF_HUB_OFFLINE HIX2_HSACO_DIR HIX2_MODEL HIX2_HOST
            HIX2_PORT HIX2_GPUS
        )
    else
        docker_prefix=(
            run --rm
            --network host
            --device /dev/kfd --device /dev/dri
            --group-add video --group-add render
            --security-opt seccomp=unconfined
            --ipc host
            --ulimit memlock=-1
            --user "$(id -u):$(id -g)"
        )
        [[ -e $MODEL ]] && docker_prefix+=(-v "$MODEL:$MODEL:ro")
        host_hf=${HF_HOME:-$HOME/.cache/huggingface}
        [[ -d $host_hf ]] && docker_prefix+=(-v "$host_hf:/cache/huggingface")
        [[ -n $SPILL_DIR && -d $SPILL_DIR ]] && docker_prefix+=(-v "$SPILL_DIR:$SPILL_DIR")
        if [[ -n ${DOCKER_ARGS:-} ]]; then
            read -r -a docker_extra <<<"$DOCKER_ARGS"
            docker_prefix+=("${docker_extra[@]}")
        fi
        docker_image=$IMAGE
        docker_cmd=("${hargs[@]}")
        engine_env_names=(HF_TOKEN HF_HUB_OFFLINE)
    fi

    plan_notes=(
        "gpus: --gpus $gpu_csv (TP=$TP)"
        "model: $MODEL"
        "args: $args_file"
    )
}

plan_extra() {
    printf '\n# --- hix2 args (rendered) ---\n%s\n' "$rendered_args"
}
