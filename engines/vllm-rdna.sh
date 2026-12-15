#!/usr/bin/env bash
# vllm-rdna engine adapter: resolves runtime env and runs vLLM with its native
# `--config <recipe>.yaml` serve config (bare or container).

ENGINE_DEFAULT_IMAGE=${LOCK_IMAGE:-ghcr.io/opengfx1030/vllm-rdna:nightly}

engine_resolve() {
    MODEL=${MODEL:-}
    SERVED_NAME=${SERVED_NAME:-}
    HOST=${HOST-127.0.0.1}
    PORT=${PORT:-18094}
    TP=${TP:-4}
    PP=${PP:-1}
    PP_PARTITION=${PP_PARTITION:-}
    SERVE_ENTRY=${SERVE_ENTRY:-cli}
    TUNED_CONFIG=${TUNED_CONFIG:-0}
    TUNABLEOP=${TUNABLEOP:-1}
    REQUIRED_VARS=${REQUIRED_VARS:-}
    PLE=${PLE:-}
    PLE_QUANT_DIR=${PLE_QUANT_DIR:-${VLLM_PLE_QUANT_DIR:-}}
    PCI_BUSES=${PCI_BUSES:-}
    RUST_FRONTEND=${RUST_FRONTEND:-0}
    IMAGE=${IMAGE:-$ENGINE_DEFAULT_IMAGE}

    [[ -n $MODEL ]] || die 'MODEL=/path/to/checkpoint is required'
    for rv in $REQUIRED_VARS; do
        [[ -n ${!rv:-} ]] || die "$rv is required by recipe '$(basename "$RD_RECIPE_FILE")'"
    done
    [[ $PORT =~ ^[0-9]+$ ]] && ((PORT >= 1 && PORT <= 65535)) ||
        die "PORT must be 1..65535 (got '$PORT')"
    [[ $TP =~ ^[0-9]+$ && $TP -ge 1 ]] || die "TP must be a positive integer (got '$TP')"
    [[ $PP =~ ^[0-9]+$ && $PP -ge 1 ]] || die "PP must be a positive integer (got '$PP')"
    [[ -n $PP_PARTITION ]] && export VLLM_PP_LAYER_PARTITION=$PP_PARTITION

    # --- PLE n-gram table --------------------------------------------------
    if [[ -z $PLE ]]; then
        if [[ -n $PLE_QUANT_DIR && ${VLLM_PLE_CPU_OFFLOAD:-0} == 1 ]]; then
            PLE=int4-disk
        elif [[ -n $PLE_QUANT_DIR ]]; then
            PLE=int4
        else
            PLE=bf16
        fi
    fi
    engram_disk=0
    case $PLE in
        bf16)
            unset VLLM_PLE_QUANT_DIR VLLM_PLE_CPU_OFFLOAD || true
            PLE_QUANT_DIR=
            ;;
        int4 | int4-disk)
            [[ -n $PLE_QUANT_DIR ]] || die "PLE=$PLE needs PLE_QUANT_DIR=/path/to/ples_int4"
            if ((rd_print == 0)); then
                [[ -f $PLE_QUANT_DIR/META.json ]] || die "PLE_QUANT_DIR=$PLE_QUANT_DIR has no META.json"
            fi
            export VLLM_PLE_QUANT_DIR=$PLE_QUANT_DIR
            if [[ $PLE == int4-disk ]]; then
                export VLLM_PLE_CPU_OFFLOAD=1
                export VLLM_PLE_OFFLOAD_READY_TIMEOUT=${VLLM_PLE_OFFLOAD_READY_TIMEOUT:-3600}
            else
                unset VLLM_PLE_CPU_OFFLOAD || true
            fi
            ;;
        exl3 | hi2-disk)
            unset VLLM_PLE_QUANT_DIR || true
            PLE_QUANT_DIR=
            export VLLM_PLE_CPU_OFFLOAD=1
            export VLLM_PLE_OFFLOAD_READY_TIMEOUT=${VLLM_PLE_OFFLOAD_READY_TIMEOUT:-3600}
            ;;
        engram-disk)
            unset VLLM_PLE_QUANT_DIR VLLM_PLE_CPU_OFFLOAD || true
            PLE_QUANT_DIR=
            engram_disk=1
            ;;
        *) die "PLE must be bf16, int4, int4-disk, exl3, hi2-disk or engram-disk (got '$PLE')" ;;
    esac

    # --- runtime defaults shared by both modes -----------------------------
    export VLLM_WORKER_MULTIPROC_METHOD=${VLLM_WORKER_MULTIPROC_METHOD:-spawn}
    export GPU_MAX_HW_QUEUES=${GPU_MAX_HW_QUEUES:-2}
    export VLLM_ROCM_USE_AITER=${VLLM_ROCM_USE_AITER:-0}
    export VLLM_ROCM_USE_AITER_MOE=${VLLM_ROCM_USE_AITER_MOE:-0}
    export TORCH_BLAS_PREFER_HIPBLASLT=${TORCH_BLAS_PREFER_HIPBLASLT:-0}
    export VLLM_BATCH_INVARIANT=${VLLM_BATCH_INVARIANT:-0}
    export ROCPROFILER_REGISTER_ENABLED=${ROCPROFILER_REGISTER_ENABLED:-0}
    export HF_HUB_OFFLINE=${HF_HUB_OFFLINE:-1} TRANSFORMERS_OFFLINE=${TRANSFORMERS_OFFLINE:-1}
    TPP=$((TP * PP))
    hip_explicit=0
    if [[ -n ${HIP_VISIBLE_DEVICES:-} || -n ${GPUIDS:-} ]]; then hip_explicit=1; fi
    export HIP_VISIBLE_DEVICES=${HIP_VISIBLE_DEVICES:-${GPUIDS:-0,1,2,3}}
    gpu_line="HIP_VISIBLE_DEVICES=${HIP_VISIBLE_DEVICES:-${GPUIDS:-0,1,2,3}}"
    tunableop_line="resolved at launch"

    if [[ -n $PCI_BUSES && $hip_explicit == 0 ]]; then
        read -r -a buses <<<"${PCI_BUSES//,/ }"
        ((${#buses[@]} == TPP)) || die "PCI_BUSES lists ${#buses[@]} GPUs but TP*PP is $TPP"
        py=""
        [[ -n ${VENV:-${VIRTUAL_ENV:-}} ]] && py=${VENV:-${VIRTUAL_ENV:-}}/bin/python
        if [[ -n $py && -x $py ]] && resolved=$(
            env -u HIP_VISIBLE_DEVICES -u ROCR_VISIBLE_DEVICES -u CUDA_VISIBLE_DEVICES \
                "$py" - "${buses[@]}" <<'PY'
import sys
import torch
want = [a.lower().split(":")[-1] for a in sys.argv[1:]]
have = {}
for i in range(torch.cuda.device_count()):
    have.setdefault("%02x" % torch.cuda.get_device_properties(i).pci_bus_id, i)
missing = [b for b in want if b not in have]
if missing:
    sys.exit("no GPU on PCI bus %s (present: %s)" % (",".join(missing), " ".join(sorted(have))))
if len(set(want)) != len(want):
    sys.exit("a PCI bus is listed twice: %s" % " ".join(want))
print(",".join(str(have[b]) for b in want))
PY
        ); then
            export HIP_VISIBLE_DEVICES=$resolved
            gpu_line="PCI_BUSES='${buses[*]}' -> HIP_VISIBLE_DEVICES=$resolved"
        elif ((rd_print)); then
            gpu_line="PCI_BUSES='${buses[*]}' (resolved at launch)"
        else
            die "PCI_BUSES='${buses[*]}' did not resolve (no torch in \$VENV); set HIP_VISIBLE_DEVICES explicitly"
        fi
    fi

    source_dir=${VLLM_TREE:-}
    runtime=${VENV:-${VIRTUAL_ENV:-}}
    if [[ $rd_mode == bare ]]; then
        if ((rd_print)); then
            source_dir=${source_dir:-/path/to/vllm-rdna}
            runtime=${runtime:-/path/to/venv}
        else
            [[ -n $source_dir ]] || die 'VLLM_TREE=/path/to/vllm-rdna is required'
            [[ -d $source_dir ]] || die "VLLM_TREE=$source_dir is not a directory"
            [[ -n $runtime ]] || die 'VENV=/path/to/venv is required (or activate one)'
            [[ -x $runtime/bin/python ]] || die "VENV=$runtime has no bin/python"
        fi
        export VLLM_TREE=$source_dir VENV=$runtime
        ROCM_SDK_ROOT=${ROCM_SDK_ROOT:-/opt/rocm/core-7.14}
        ROCM_SDK_LIB=$runtime/lib/python3.12/site-packages/_rocm_sdk_libraries/lib
        ROCM_SDK=$runtime/lib/python3.12/site-packages/_rocm_sdk_core/lib
        export LD_LIBRARY_PATH="$ROCM_SDK_LIB:$ROCM_SDK:$ROCM_SDK/host-math/lib:$ROCM_SDK/rocm_sysdeps/lib:$ROCM_SDK/core/lib:$runtime/lib/python3.12/site-packages/torch/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
        export ROCM_HOME=${ROCM_HOME:-$ROCM_SDK_ROOT} ROCM_PATH=${ROCM_PATH:-$ROCM_SDK_ROOT}
        export HIP_PATH=${HIP_PATH:-$ROCM_SDK_ROOT} HIP_ROOT_DIR=${HIP_ROOT_DIR:-$ROCM_SDK_ROOT}
        export PATH="$ROCM_SDK_ROOT/bin:$PATH"
        export PYTHONPATH="$source_dir${PYTHONPATH:+:$PYTHONPATH}"

        if [[ -n $source_dir && -r $source_dir/tools/rdna2_028/tunableop_env.sh ]]; then
            # shellcheck source=/dev/null
            source "$source_dir/tools/rdna2_028/tunableop_env.sh"
            if [[ ${TUNABLEOP:-1} == 1 ]]; then
                if ((rd_print)); then
                    tunableop_line="fork rows under ${TUNABLEOP_ROOT:-$source_dir/tunableop} (auto-selected at launch)"
                else
                    TUNABLEOP_RANKS=$TPP configure_tunableop \
                        "$ROCM_SDK_LIB/librocblas.so.5" "${TUNABLEOP_ROOT:-$source_dir/tunableop}" || exit 1
                fi
            else
                export PYTORCH_TUNABLEOP_ENABLED=0 PYTORCH_TUNABLEOP_TUNING=0
                tunableop_line="disabled (TUNABLEOP=0)"
            fi
        else
            if ((rd_print)); then
                tunableop_line="fork helper not found under VLLM_TREE (launch uses auto rows)"
            else
                export PYTORCH_TUNABLEOP_ENABLED=1 PYTORCH_TUNABLEOP_TUNING=0
                export PYTORCH_TUNABLEOP_HIPBLASLT_ENABLED=0
                export PYTORCH_TUNABLEOP_FILENAME=${TUNABLEOP_FILE:-$HOME/.cache/tunableop/tunableop_results.csv}
                tunableop_line="per-user rows at $PYTORCH_TUNABLEOP_FILENAME (fork helper not found)"
            fi
        fi
        if [[ $TUNED_CONFIG == 1 ]]; then
            export VLLM_TUNED_CONFIG_FOLDER=${VLLM_TUNED_CONFIG_FOLDER:-$source_dir/tuned-moe}
        fi
        TRITON_CACHE_DIR=${TRITON_CACHE_DIR:-$RD_CACHE_DIR/vllm-rdna/triton}
        TORCHINDUCTOR_CACHE_DIR=${TORCHINDUCTOR_CACHE_DIR:-$RD_CACHE_DIR/vllm-rdna/inductor}
        TORCH_EXTENSIONS_DIR=${TORCH_EXTENSIONS_DIR:-$RD_CACHE_DIR/vllm-rdna/extensions}
        export TRITON_CACHE_DIR TORCHINDUCTOR_CACHE_DIR TORCH_EXTENSIONS_DIR
    else
        unset PYTHONPATH LD_LIBRARY_PATH || true
        source_dir=${source_dir:-/src/vllm}
        if [[ $TUNED_CONFIG == 1 ]]; then
            export VLLM_TUNED_CONFIG_FOLDER=${VLLM_TUNED_CONFIG_FOLDER:-/src/vllm/tuned-moe}
        fi
        if [[ -n ${TUNABLEOP_DIR:-} ]]; then
            export PYTORCH_TUNABLEOP_ENABLED=1 PYTORCH_TUNABLEOP_TUNING=0
            export PYTORCH_TUNABLEOP_FILENAME=$TUNABLEOP_DIR/tunableop_results.csv
            tunableop_line="rows in $TUNABLEOP_DIR (mounted image path)"
        else
            tunableop_line="image default rows (set TUNABLEOP_DIR=... for a named set)"
        fi
    fi

    # --- native vLLM serve config -----------------------------------------
    cfg_template=$RD_RECIPE_DIR/${RD_RECIPE_STEM}.yaml
    [[ -f $cfg_template ]] || die "missing engine config $cfg_template"
    tag=${RECIPE_REL#recipes/$ENGINE/}
    tag=${tag%.env}
    tag=${tag//\//_}
    cfg=${CONFIG_OUT:-$RD_CACHE_DIR/vllm-rdna/$tag.yaml}
    if [[ $cfg != /* ]]; then cfg=$PWD/$cfg; fi
    if ((rd_print == 0)); then
        rd_render_file "$cfg_template" "$cfg"
    else
        rendered_cfg=$(rd_expand_text "$(<"$cfg_template")")
    fi

    case $SERVE_ENTRY in
        cli) py_args=(-m vllm.entrypoints.cli.main serve) ;;
        api) py_args=(-m vllm.entrypoints.openai.api_server) ;;
        *) die "SERVE_ENTRY must be 'cli' or 'api' (got '$SERVE_ENTRY')" ;;
    esac

    if [[ $RUST_FRONTEND == 1 ]]; then
        [[ $SERVE_ENTRY == cli ]] || die "RUST_FRONTEND=1 requires SERVE_ENTRY=cli (got '$SERVE_ENTRY')"
        export VLLM_USE_RUST_FRONTEND=1
        if [[ $rd_mode == docker ]]; then
            export VLLM_RUST_FRONTEND_PATH=${VLLM_RUST_FRONTEND_PATH:-/src/vllm/vllm/vllm-rs}
        else
            export VLLM_RUST_FRONTEND_PATH=${VLLM_RUST_FRONTEND_PATH:-${source_dir:-}/vllm/vllm-rs}
        fi
    fi

    args=(--model "$MODEL" --config "$cfg")
    if [[ ${TOKENIZER_COMPAT:-0} == 1 && -d $MODEL/tokenizer-compat ]]; then
        args+=(--tokenizer "$MODEL/tokenizer-compat")
    fi
    if [[ $engram_disk == 1 ]]; then
        args+=(--engram-config '{"disk_offload":true}')
    fi

    plan_notes=(
        "tunableop: $tunableop_line"
        "entry: $SERVE_ENTRY"
        "ple: $PLE${PLE_QUANT_DIR:+ ($PLE_QUANT_DIR)}"
        "gpus: $gpu_line"
        "config: $cfg"
    )
    engine_env_names=(
        LD_LIBRARY_PATH ROCM_HOME ROCM_PATH HIP_PATH HIP_ROOT_DIR PYTHONPATH
        HF_HUB_OFFLINE TRANSFORMERS_OFFLINE HF_TOKEN HF_HOME HIP_VISIBLE_DEVICES
        VLLM_WORKER_MULTIPROC_METHOD GPU_MAX_HW_QUEUES ROCPROFILER_REGISTER_ENABLED
        VLLM_ROCM_USE_AITER VLLM_ROCM_USE_AITER_MOE TORCH_BLAS_PREFER_HIPBLASLT
        VLLM_BATCH_INVARIANT TRITON_CACHE_DIR TORCHINDUCTOR_CACHE_DIR TORCH_EXTENSIONS_DIR
        PYTORCH_TUNABLEOP_ENABLED PYTORCH_TUNABLEOP_TUNING PYTORCH_TUNABLEOP_HIPBLASLT_ENABLED
        PYTORCH_TUNABLEOP_FILENAME VLLM_TUNED_CONFIG_FOLDER VLLM_PLE_CPU_OFFLOAD
        VLLM_PLE_OFFLOAD_READY_TIMEOUT VLLM_PLE_QUANT_DIR VLLM_PP_LAYER_PARTITION
        PYTORCH_CUDA_ALLOC_CONF VLLM_USE_RUST_FRONTEND VLLM_RUST_FRONTEND_PATH
    )

    if [[ $rd_mode == bare ]]; then
        run_cmd=("$runtime/bin/python" "${py_args[@]}" "${args[@]}")
        RUN_CWD=${RUN_CWD:-$RD_CACHE_DIR/vllm-rdna/run}
    else
        docker_prefix=(
            run --rm
            --device /dev/kfd --device /dev/dri
            --group-add video --group-add render
            --security-opt seccomp=unconfined
            --ipc host --network host
            --shm-size "${SHM_SIZE:-16g}"
            --entrypoint python
        )
        [[ -d $MODEL ]] && docker_prefix+=(-v "$MODEL:$MODEL:ro")
        docker_prefix+=(-v "$cfg:$cfg:ro")
        if [[ -n ${GGUF_DIR:-} && -d $GGUF_DIR ]]; then
            docker_prefix+=(-v "$GGUF_DIR:$GGUF_DIR:ro")
        fi
        if [[ -n $PLE_QUANT_DIR && -d $PLE_QUANT_DIR ]]; then
            docker_prefix+=(-v "$PLE_QUANT_DIR:$PLE_QUANT_DIR:ro")
        fi
        if [[ -d ${HF_HOME:-$HOME/.cache/huggingface} ]]; then
            docker_prefix+=(-v "${HF_HOME:-$HOME/.cache/huggingface}:/root/.cache/huggingface")
        fi
        if [[ -n ${DOCKER_ARGS:-} ]]; then
            read -r -a docker_extra <<<"$DOCKER_ARGS"
            docker_prefix+=("${docker_extra[@]}")
        fi
        docker_image=$IMAGE
        docker_cmd=("${py_args[@]}" "${args[@]}")
    fi
}

plan_extra() {
    printf '\n# --- vllm config (rendered) ---\n%s\n' "$rendered_cfg"
}
