#!/usr/bin/env bash
# hix2 engine adapter: builds the `hix2 serve` command (bare or container).

ENGINE_DEFAULT_IMAGE=${LOCK_IMAGE:-ghcr.io/blivioniag/hix2:latest}

engine_resolve() {
    MODEL=${MODEL:-}
    SERVED_NAME=${SERVED_NAME:-}
    HOST=${HOST:-127.0.0.1}
    PORT=${PORT:-8000}
    GPUS=${GPUS:-${HIX2_GPUS:-0}}
    TP=${TP:-}
    KV_DTYPE=${KV_DTYPE:-}
    GMEM=${GMEM:-}
    MAXLEN=${MAXLEN:-}
    SEQS=${SEQS:-}
    MOE_ACT=${MOE_ACT:-}
    RAM_BUDGET_MB=${RAM_BUDGET_MB:-}
    SPILL_DIR=${SPILL_DIR:-}
    SPECULATOR=${SPECULATOR:-}
    MTP_MODEL=${MTP_MODEL:-}
    DFLASH2_MODEL=${DFLASH2_MODEL:-}
    PROFILE=${PROFILE:-}
    AUTOTUNE=${AUTOTUNE:-}
    TUNE_CACHE_DIR=${TUNE_CACHE_DIR:-}
    REVISION=${REVISION:-}
    CACHE_DIR=${CACHE_DIR:-}
    TOKENIZER=${TOKENIZER:-}
    ARCH=${ARCH:-}
    BACKEND=${BACKEND:-kfd}
    HSACO_DIR=${HSACO_DIR:-}
    OFFLINE=${OFFLINE:-0}
    PRUNE_SAFETENSORS=${PRUNE_SAFETENSORS:-0}
    EXTRA_ARGS=${EXTRA_ARGS:-}
    IMAGE=${IMAGE:-$ENGINE_DEFAULT_IMAGE}

    [[ -n $MODEL ]] || die 'MODEL=/path/to/model.hix2pack (or checkpoint dir / HuggingFace repo id) is required'
    [[ $PORT =~ ^[0-9]+$ ]] && ((PORT >= 1 && PORT <= 65535)) || die "PORT must be 1..65535 (got '$PORT')"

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

    case $BACKEND in kfd | hip) ;; *) die "BACKEND must be kfd or hip for serve (got '$BACKEND')" ;; esac
    if [[ -n $KV_DTYPE ]]; then
        case $KV_DTYPE in auto | fp16 | int8) ;; *) die "KV_DTYPE must be auto, fp16 or int8 for hix2 (got '$KV_DTYPE')" ;; esac
    fi
    if [[ -n $MOE_ACT ]]; then
        case $MOE_ACT in a8 | a16) ;; *) die "MOE_ACT must be a8 or a16 (got '$MOE_ACT')" ;; esac
    fi
    if [[ -n $AUTOTUNE ]]; then
        case $AUTOTUNE in off | calibrate | bandit) ;; *) die "AUTOTUNE must be off, calibrate or bandit (got '$AUTOTUNE')" ;; esac
    fi
    if [[ -n $PROFILE ]]; then
        case $PROFILE in off | step | phase | full) ;; *) die "PROFILE must be off, step, phase or full (got '$PROFILE')" ;; esac
    fi
    if [[ -n $SPECULATOR ]]; then
        case $SPECULATOR in auto | mtp | dflash2 | dspark | none) ;; *) die "SPECULATOR must be auto, mtp, dflash2, dspark or none (got '$SPECULATOR')" ;; esac
    fi

    hargs=(serve --model "$MODEL" --host "$HOST" --port "$PORT" --gpus "$gpu_csv")
    [[ -n $SERVED_NAME ]] && hargs+=(--served-model-name "$SERVED_NAME")
    [[ -n $MAXLEN ]] && hargs+=(--max-seq-len "$MAXLEN")
    [[ -n $SEQS ]] && hargs+=(--max-active-seqs "$SEQS")
    [[ -n $KV_DTYPE ]] && hargs+=(--kv-cache "$KV_DTYPE")
    [[ -n $GMEM ]] && hargs+=(--gpu-memory-utilization "$GMEM")
    [[ -n $MOE_ACT ]] && hargs+=(--moe-act "$MOE_ACT")
    [[ -n $RAM_BUDGET_MB ]] && hargs+=(--ram-budget-mb "$RAM_BUDGET_MB")
    [[ -n $SPILL_DIR ]] && hargs+=(--spill-dir "$SPILL_DIR")
    [[ -n $SPECULATOR ]] && hargs+=(--speculator "$SPECULATOR")
    [[ -n $MTP_MODEL ]] && hargs+=(--mtp-model "$MTP_MODEL")
    [[ -n $DFLASH2_MODEL ]] && hargs+=(--dflash2-model "$DFLASH2_MODEL")
    [[ -n $PROFILE ]] && hargs+=(--profile "$PROFILE")
    [[ -n $AUTOTUNE ]] && hargs+=(--autotune "$AUTOTUNE")
    [[ -n $TUNE_CACHE_DIR ]] && hargs+=(--tune-cache-dir "$TUNE_CACHE_DIR")
    [[ -n $REVISION ]] && hargs+=(--revision "$REVISION")
    [[ -n $CACHE_DIR ]] && hargs+=(--cache-dir "$CACHE_DIR")
    [[ -n $TOKENIZER ]] && hargs+=(--tokenizer "$TOKENIZER")
    [[ -n $ARCH ]] && hargs+=(--arch "$ARCH")
    hargs+=(--backend "$BACKEND")
    [[ -n $HSACO_DIR ]] && hargs+=(--hsaco-dir "$HSACO_DIR")
    case ${OFFLINE,,} in 1 | true | on | yes) hargs+=(--offline) ;; 0 | false | off | no | "") ;; *) die "OFFLINE must be 1 or 0 (got '$OFFLINE')" ;; esac
    case ${PRUNE_SAFETENSORS,,} in 1 | true | on | yes) hargs+=(--prune-safetensors) ;; 0 | false | off | no | "") ;; *) die "PRUNE_SAFETENSORS must be 1 or 0 (got '$PRUNE_SAFETENSORS')" ;; esac
    if [[ -n $EXTRA_ARGS ]]; then
        read -r -a extra <<<"$EXTRA_ARGS"
        hargs+=("${extra[@]}")
    fi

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
        # The binary probes ./zig-out/hsaco first; run from the tree root when given.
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
    )
}
