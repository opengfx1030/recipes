# recipes

Serving recipes for gfx1030 (Radeon PRO V620) on three engines:

- [vllm-rdna](https://github.com/opengfx1030/vllm-rdna) — Python / ROCm
- [radiance](https://github.com/opengfx1030/radiance) — C++ / HIP (`libgfx1030`)
- [hix2](https://github.com/BlivionIaG/hix2) — bare-metal Zig

One file per engine + model + quantization + topology. `serve.sh` resolves a
recipe to the exact environment and command, bare or in a container. Validated
engine commits and default images are pinned in `engines.lock`.

## Run

```bash
./serve.sh --list
PRINT=1 MODEL=/ckpt ./serve.sh RECIPE=radiance/qwen4exp/Qwen3.8-Flash-Next/iqr-v4_tp4
MODEL=/ckpt ./serve.sh RECIPE=hix2/qwen4exp/Qwen3.8-Flash-Next/hi2pack-3.9bpw_tp4
VLLM_TREE=/src/vllm-rdna VENV=/venv MODEL=/ckpt \
  ./serve.sh RECIPE=vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp2
MODEL=/ckpt ./serve.sh RECIPE=... MODE=docker IMAGE=ghcr.io/...
```

`MODEL` is required (`GGUF_DIR` too for the vLLM GGUF recipe). Bare mode uses:

| Engine | Binary |
| --- | --- |
| `vllm-rdna` | `VENV/bin/python` + `VLLM_TREE` |
| `radiance` | `RADIANCE_BIN`, or `RADIANCE_TREE/build/bin/radiance`, else `radiance` |
| `hix2` | `HIX2_BIN`, or `HIX2_TREE/zig-out/bin/hix2`, else `hix2` |

Precedence: trailing `KEY=value` > caller environment > recipe > shared layer.
`PRINT=1` prints the resolved plan and exits. `DOCKER_ARGS` adds `docker run`
flags (e.g. `-v`). `RECIPE=` takes a path under `recipes/` or a unique bare name.

## Layout

```
recipes/<engine>/<family>/<model>/<quant>_<parallelism>[_<variant>].env
lib/<engine>/       shared defaults
engines/<engine>.sh key -> env + argv/YAML
engines.lock        pinned commit + default image per engine
serve.sh            loader + launcher
check.sh            offline gate (all recipes, both modes)
check-upstream.sh   vllm-rdna plan parity vs fork launcher
```

A recipe is a shell `KEY=value` file. It may `source "$RD_REPO/<path>"` another
recipe or `lib/<engine>/...`. `hi2pack-` marks hix2 recipes so bare names are
unique across engines.

## Recipes

### vllm-rdna

| Recipe | TP x PP | Port | Notes |
| --- | --- | --- | --- |
| `vllm-rdna/deepseek-v4/DeepSeek-V4-Flash/k128-fp8-mxfp4_tp4` | 4x1 | 18300 | fp8 KV, MXFP4 experts |
| `vllm-rdna/hy4/Hy4-Flash/hi2-3.5bpw_tp4_rust` | 4x1 | 18297 | HI2 3.5 bpw, DFly, Rust |
| `vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp1` | 1x1 | 18226 | HI2 3.51 bpw |
| `vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp1_dspark` | 1x1 | 18226 | DSpark 7/2 |
| `vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp1_rust` | 1x1 | 18226 | DSpark, Rust |
| `vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp2` | 2x1 | 18227 | DSpark 7/2 |
| `vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp2_rust` | 2x1 | 18227 | DSpark, Rust |
| `vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp8_rust` | 8x1 | 18228 | DSpark, 8 cards, Rust |
| `vllm-rdna/inkling2/Inkling-2-Mini/nvfp4-mxfp8_tp1` | 1x1 | 18221 | NVFP4+MXFP8 |
| `vllm-rdna/inkling2/Inkling-2-Mini/nvfp4-mxfp8_tp1_dspark` | 1x1 | 18221 | DSpark 7/2 |
| `vllm-rdna/inkling2/Inkling-2-Mini/nvfp4-mxfp8_tp1_offload` | 1x1 | 18221 | MoE expert offload |
| `vllm-rdna/inkling2/Inkling-2-Mini/nvfp4-mxfp8_tp2` | 2x1 | 18222 | DSpark 7/2 |
| `vllm-rdna/inkling2/Inkling-2-Mini/nvfp4-mxfp8_tp4` | 4x1 | 18223 | DSpark 7/2 |
| `vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp1_rust` | 1x1 | 18210 | MTP2, INT4 KV, Rust |
| `vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp2_breakable` | 2x1 | 18094 | breakable graphs |
| `vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp2_rust` | 2x1 | 18210 | W8A8, MTP2, Rust |
| `vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp2_w4a16` | 2x1 | 18210 | W4A16 |
| `vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp2_w4a8` | 2x1 | 18210 | W4A8 prefill |
| `vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp2_w8a8` | 2x1 | 18210 | W8A8 prefill |
| `vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp4` | 4x1 | 18210 | W4A16, W4A8 prefill |
| `vllm-rdna/qwen3.5/Qwen3.8-27B/exl3-3.0bpw_tp4` | 4x1 | 18105 | EXL3 |
| `vllm-rdna/qwen3.5/Qwen3.8-27B/hi2-3.0bpw_tp1_rust` | 1x1 | 18211 | HI2, MTP2, Rust |
| `vllm-rdna/qwen3.5/Qwen3.8-27B/hi2-3.0bpw_tp2` | 2x1 | 18211 | HI2 |
| `vllm-rdna/qwen3.5/Qwen3.8-27B/hi2-3.0bpw_tp2_mtp2` | 2x1 | 18211 | HI2 + MTP2 |
| `vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp1_pp3` | 1x3 | 18096 | text only |
| `vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp1_pp3_mtp2` | 1x3 | 18097 | PP3 + MTP2 |
| `vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp0` | 4x1 | 18096 | plain decode |
| `vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp0_agentic` | 4x1 | 18094 | agentic parsers |
| `vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp2` | 4x1 | 18096 | MTP2 |
| `vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp2_dflash2` | 4x1 | 18096 | DFlash2 drafter |
| `vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp2_leapquant` | 4x1 | 18096 | LeapQuant GDN |
| `vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_pp2_mtp2` | 4x2 | 18099 | TP4 x PP2 |
| `vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp8_mtp2` | 8x1 | 18098 | TP8/EP8 |
| `vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/exl3_tp4_mtp0` | 4x1 | 18094 | EXL3 |
| `vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/fitq_tp4_mtp0` | 4x1 | 18096 | FITQ |
| `vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/fitq_tp4_mtp2_dflash2` | 4x1 | 18096 | FITQ + DFlash2 |
| `vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/gguf-q4_k_xl_tp4_mtp0` | 4x1 | 18096 | GGUF Q4_K_XL |
| `vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/w4a16-w8a8_tp2_offload_rust` | 2x1 | 18766 | offload, Rust |
| `vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/w4a16-w8a8_tp4_mtp2` | 4x1 | 18096 | W8A8 prefill, MTP2 |
| `vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/w4a16-w8a8_tp4_mtp4_adaptive` | 4x1 | 18096 | MTP4 adaptive |
| `vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/w4a16-w8a8_tp4_rust` | 4x1 | 18097 | INT8 KV, Rust |
| `vllm-rdna/qwen4exp/Qwen4-35B-A3B/bf16_tp4_mtp0` | 4x1 | 18120 | BF16->FP16, vision |
| `vllm-rdna/qwen4exp/Qwen4-35B-A3B/bf16_tp4_mtp2` | 4x1 | 18120 | BF16->FP16, MTP2 |
| `vllm-rdna/qwen4exp/Qwen4-35B-A3B/hi2-4.0bpw_tp1` | 1x1 | 18120 | HI2 4 bpw, vision |
| `vllm-rdna/qwen4exp/Qwen4-35B-A3B/hi2-4.0bpw_tp2` | 2x1 | 18120 | HI2 4 bpw, vision |

### radiance

`CARDS` is the top-level `cards:` list; `MODEL` is a `.rad` container, HF id, or checkpoint dir.

| Recipe | Cards | TP | Port | Notes |
| --- | --- | --- | --- | --- |
| `radiance/qwen4exp/Qwen3.8-Flash-Next/iqr-v4_tp4` | 4 | 4 | 18310 | IQR-V4, i8 KV, MTP 3 |
| `radiance/qwen4exp/Qwen3.8-Flash-Next/iqr-v4_tp4_i4r` | 4 | 4 | 18310 | IQR-V4, i4r KV |
| `radiance/qwen4exp/Qwen4-35B-A3B/iq8r_tp4` | 4 | 4 | 18310 | IQ8R, i8 KV |
| `radiance/qwen3.5/Qwen3.8-27B/iq8r-dflash_tp2` | 2 | 2 | 18310 | IQ8R + DFlash2 |
| `radiance/inkling2/Inkling-2-Mini/iqr-v4_tp1` | 1 | 1 | 18310 | IQR-V4 |

### hix2

`GPUS` is hix2's `--gpus` list; TP is its length. `MODEL` is `.hix2pack`, dir, or HF id.

| Recipe | GPUs | TP | Port | Notes |
| --- | --- | --- | --- | --- |
| `hix2/qwen4exp/Qwen3.8-Flash-Next/hi2pack-3.9bpw_tp4` | 4 | 4 | 18320 | HI2 3.9 bpw, int8 KV |
| `hix2/qwen4exp/Qwen4-35B-A3B/hi2pack-4.0bpw_tp1` | 1 | 1 | 18320 | HI2 4 bpw |
| `hix2/qwen4exp/Qwen4-35B-A3B/hi2pack-4.0bpw_tp4` | 4 | 4 | 18320 | HI2 4 bpw |
| `hix2/inkling2/Inkling-2-Mini/hi2pack-3.5bpw_tp1` | 1 | 1 | 18320 | HI2 3.5 bpw |
| `hix2/inkling2/Inkling-2-Mini/hi2pack-3.5bpw_tp2` | 2 | 2 | 18320 | HI2 3.5 bpw |
| `hix2/lfm3/LFM3-Omni/bf16_tp1` | 1 | 1 | 18320 | bf16 Omni |

## Keys

Common: `MODEL`, `SERVED_NAME`, `HOST`, `PORT`, `TP`, `MAXLEN`, `SEQS`,
`MAXBAT`, `KV_DTYPE`, `GMEM`, `EXTRA_ARGS`, `DOCKER_ARGS`.

- **vllm-rdna**: the fork launcher's keys (`SERVE_ENTRY`, `PP`, `KV`, `MTP`,
  `SPEC_CONFIG`, `ATTN`, `FEATURES`, `PLE`, `PLE_QUANT_DIR`, `TUNED_CONFIG`,
  `TUNABLEOP*`, `W4A8`, `RDNA_AR`, `P2P`, `ALLOC_CONF`, `RUST_FRONTEND`,
  `CG_*`/`COMPILE_MODE`, `DECODE_STALL_*`).
- **radiance**: `CARDS`, `TP`, `MAXLEN`, `SEQS`, `MAXBAT`, `KV_DTYPE` (`bf16`,
  `i8`, `i6r`, `i4r`, `fp8`), `NUM_SPEC`, `DRAFT_WINDOW`, `DRAFT_COUPLING`,
  `PREFIX_CACHE_MIB`, `PLACEMENT`, `HOST_POOL_MIB`, `VISION_TOWER`,
  `STATE_DTYPE`, `TP_WIRE`, `GPU_HEADROOM_MIB`, `EXTRA_YAML` (model-level YAML).
  `CHECK=1` passes `--check`.
- **hix2**: `GPUS`, `MAXLEN`, `SEQS`, `KV_DTYPE` (`auto`, `fp16`, `int8`),
  `GMEM`, `MOE_ACT`, `RAM_BUDGET_MB`, `SPILL_DIR`, `SPECULATOR`, `MTP_MODEL`,
  `DFLASH2_MODEL`, `PROFILE`, `AUTOTUNE`, `REVISION`, `CACHE_DIR`, `TOKENIZER`,
  `ARCH`, `BACKEND`, `HSACO_DIR`, `OFFLINE=1`, `PRUNE_SAFETENSORS=1`.

Engine docs cover the rest: [radiance GUIDE](https://github.com/opengfx1030/radiance/blob/gfx1030/docs/GUIDE.md),
[hix2 MANUAL](https://github.com/BlivionIaG/hix2/blob/main/docs/MANUAL.md),
[vllm-rdna serving](https://github.com/opengfx1030/vllm-rdna/blob/rdna_extras/docs/rdna/serving.md).

## Devices and containers

- **vllm-rdna**: `HIP_VISIBLE_DEVICES`, `GPUIDS`, or `PCI_BUSES` (bus numbers,
  resolved to HIP indices).
- **radiance**: `CARDS` selects cards; do not hide them with
  `HIP_VISIBLE_DEVICES`/`ROCR_VISIBLE_DEVICES`.
- **hix2**: `GPUS` is hix2's own index list, not a HIP filter.
- Docker passes `/dev/kfd`, `/dev/dri`, video/render groups, seccomp unconfined,
  host networking, and mounts local `MODEL` paths read-only. vllm adds
  `--ipc host` and 16 GiB shm.

## Check

```bash
./check.sh            # every recipe, bare + docker; precedence and isolation
./check-upstream.sh   # vllm-rdna argv + env parity vs the pinned fork launcher
```

`check.sh` needs only bash and coreutils (plus `awk`/`sed`/`grep`/`find`).
`check-upstream.sh` adds `curl` only when fetching; `--tree PATH` is offline.
It pins the fork commit from `engines.lock` and expects 45/45 matching plans.
