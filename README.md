# recipes

Serving recipes for gfx1030 (Radeon PRO V620) on [vllm-rdna](https://github.com/opengfx1030/vllm-rdna),
[radiance](https://github.com/opengfx1030/radiance) and
[hix2](https://github.com/BlivionIaG/hix2). `serve.sh` resolves a recipe to the
exact command, bare or Docker. Pins: [`engines.lock`](engines.lock).

## Run

```bash
./serve.sh --list
PRINT=1 MODEL=/ckpt ./serve.sh RECIPE=radiance/qwen4exp/Qwen3.8-Flash-Next/iqr-v4_tp4
MODEL=/ckpt ./serve.sh RECIPE=hix2/qwen4exp/Qwen3.8-Flash-Next/hi2pack-3.9bpw_tp4
MODEL=/ckpt ./serve.sh RECIPE=... MODE=docker IMAGE=ghcr.io/...
```

`MODEL` is required (`GGUF_DIR` too for GGUF). Bare binaries: vllm-rdna uses
`VENV` + `VLLM_TREE`; radiance uses `RADIANCE_BIN` / `RADIANCE_TREE` / PATH;
hix2 uses `HIX2_BIN` / `HIX2_TREE` / PATH. Trailing `KEY=value` overrides the
caller env, the recipe and `lib/<engine>/`. `PRINT=1` prints the plan;
`DOCKER_ARGS` adds docker flags. Recipes can be given by path or unique bare
name.

Docs: [radiance GUIDE](https://github.com/opengfx1030/radiance/blob/gfx1030/docs/GUIDE.md) ·
[hix2 MANUAL](https://github.com/BlivionIaG/hix2/blob/main/docs/MANUAL.md) ·
[vllm-rdna serving](https://github.com/opengfx1030/vllm-rdna/blob/rdna_extras/docs/rdna/serving.md).

## vllm-rdna

### Flash-Next

| Recipe | Notes |
| --- | --- |
| [w4a16 tp4 mtp0](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp0.env) | plain decode |
| [w4a16 tp4 agentic](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp0_agentic.env) | agentic parsers |
| [w4a16 tp4 mtp2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp2.env) | MTP 2 |
| [w4a16 mtp2 dflash2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp2_dflash2.env) | DFlash2 drafter |
| [w4a16 mtp2 leapquant](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp2_leapquant.env) | LeapQuant GDN |
| [w4a16 tp4 pp2 mtp2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_pp2_mtp2.env) | TP4 × PP2 |
| [w4a16 tp8 mtp2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp8_mtp2.env) | TP8 / EP8 |
| [w4a16 pp3 tp1](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp1_pp3.env) | text only |
| [w4a16 pp3 mtp2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp1_pp3_mtp2.env) | PP3 + MTP 2 |
| [w8a8 tp4 mtp2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/w4a16-w8a8_tp4_mtp2.env) | W8A8 prefill |
| [w8a8 mtp4 adaptive](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/w4a16-w8a8_tp4_mtp4_adaptive.env) | MTP 4 adaptive |
| [w8a8 tp4 rust](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/w4a16-w8a8_tp4_rust.env) | INT8 KV, Rust |
| [w8a8 tp2 offload](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/w4a16-w8a8_tp2_offload_rust.env) | MoE offload, Rust |
| [exl3 tp4](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/exl3_tp4_mtp0.env) | EXL3 |
| [fitq tp4](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/fitq_tp4_mtp0.env) | FITQ |
| [fitq mtp2 dflash2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/fitq_tp4_mtp2_dflash2.env) | FITQ + DFlash2 |
| [gguf tp4](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/gguf-q4_k_xl_tp4_mtp0.env) | GGUF Q4_K_XL |

### Qwen4-35B

| Recipe | Notes |
| --- | --- |
| [bf16 tp4](recipes/vllm-rdna/qwen4exp/Qwen4-35B-A3B/bf16_tp4_mtp0.env) | BF16→FP16, vision |
| [bf16 tp4 mtp2](recipes/vllm-rdna/qwen4exp/Qwen4-35B-A3B/bf16_tp4_mtp2.env) | BF16→FP16, MTP 2 |
| [hi2 tp1](recipes/vllm-rdna/qwen4exp/Qwen4-35B-A3B/hi2-4.0bpw_tp1.env) | HI2 4 bpw, vision |
| [hi2 tp2](recipes/vllm-rdna/qwen4exp/Qwen4-35B-A3B/hi2-4.0bpw_tp2.env) | HI2 4 bpw, vision |

### Qwen3.8-27B

| Recipe | Notes |
| --- | --- |
| [awq tp4](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp4.env) | W4A16, W4A8 prefill |
| [awq tp2 w4a16](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp2_w4a16.env) | W4A16 |
| [awq tp2 w4a8](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp2_w4a8.env) | W4A8 prefill |
| [awq tp2 w8a8](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp2_w8a8.env) | W8A8 prefill |
| [awq tp2 rust](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp2_rust.env) | MTP 2, Rust |
| [awq tp1 rust](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp1_rust.env) | MTP 2, INT4 KV, Rust |
| [awq tp2 breakable](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp2_breakable.env) | breakable graphs |
| [hi2 tp2](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/hi2-3.0bpw_tp2.env) | HI2 3.0 bpw |
| [hi2 tp2 mtp2](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/hi2-3.0bpw_tp2_mtp2.env) | HI2 + MTP 2 |
| [hi2 tp1 rust](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/hi2-3.0bpw_tp1_rust.env) | HI2, Rust |
| [exl3 tp4](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/exl3-3.0bpw_tp4.env) | EXL3 |

### Inkling-2

| Recipe | Notes |
| --- | --- |
| [hi2 tp1](recipes/vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp1.env) | 262K |
| [hi2 tp1 dspark](recipes/vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp1_dspark.env) | DSpark 7/2 |
| [hi2 tp1 rust](recipes/vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp1_rust.env) | DSpark, Rust |
| [hi2 tp2](recipes/vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp2.env) | DSpark 7/2 |
| [hi2 tp2 rust](recipes/vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp2_rust.env) | DSpark, Rust |
| [hi2 tp8 rust](recipes/vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp8_rust.env) | DSpark, 8 cards |
| [nvfp4 tp1](recipes/vllm-rdna/inkling2/Inkling-2-Mini/nvfp4-mxfp8_tp1.env) | NVFP4+MXFP8 |
| [nvfp4 tp1 dspark](recipes/vllm-rdna/inkling2/Inkling-2-Mini/nvfp4-mxfp8_tp1_dspark.env) | DSpark 7/2 |
| [nvfp4 tp1 offload](recipes/vllm-rdna/inkling2/Inkling-2-Mini/nvfp4-mxfp8_tp1_offload.env) | MoE offload |
| [nvfp4 tp2](recipes/vllm-rdna/inkling2/Inkling-2-Mini/nvfp4-mxfp8_tp2.env) | DSpark 7/2 |
| [nvfp4 tp4](recipes/vllm-rdna/inkling2/Inkling-2-Mini/nvfp4-mxfp8_tp4.env) | DSpark 7/2 |

### Other

| Recipe | Notes |
| --- | --- |
| [DeepSeek-V4 fp8 mxfp4](recipes/vllm-rdna/deepseek-v4/DeepSeek-V4-Flash/k128-fp8-mxfp4_tp4.env) | fp8 KV, MXFP4 experts |
| [Hy4 hi2 3.5 rust](recipes/vllm-rdna/hy4/Hy4-Flash/hi2-3.5bpw_tp4_rust.env) | DFly, Rust |

## radiance

| Model | Recipe | Notes |
| --- | --- | --- |
| Flash-Next | [i8 tp4](recipes/radiance/qwen4exp/Qwen3.8-Flash-Next/iqr-v4_tp4.env) | IQR-V4, MTP 3 |
| Flash-Next | [i4r tp4](recipes/radiance/qwen4exp/Qwen3.8-Flash-Next/iqr-v4_tp4_i4r.env) | IQR-V4, i4r KV |
| Qwen4-35B | [i8 tp4](recipes/radiance/qwen4exp/Qwen4-35B-A3B/iq8r_tp4.env) | IQ8R |
| Qwen3.8-27B | [i8 dflash tp2](recipes/radiance/qwen3.5/Qwen3.8-27B/iq8r-dflash_tp2.env) | IQ8R + DFlash2 |
| Inkling-2 | [i8 tp1](recipes/radiance/inkling2/Inkling-2-Mini/iqr-v4_tp1.env) | IQR-V4 |

## hix2

| Model | Recipe | Notes |
| --- | --- | --- |
| Flash-Next | [3.9b tp4](recipes/hix2/qwen4exp/Qwen3.8-Flash-Next/hi2pack-3.9bpw_tp4.env) | int8 KV |
| Qwen4-35B | [4.0b tp1](recipes/hix2/qwen4exp/Qwen4-35B-A3B/hi2pack-4.0bpw_tp1.env) | one card |
| Qwen4-35B | [4.0b tp4](recipes/hix2/qwen4exp/Qwen4-35B-A3B/hi2pack-4.0bpw_tp4.env) | TP4 |
| Inkling-2 | [3.5b tp1](recipes/hix2/inkling2/Inkling-2-Mini/hi2pack-3.5bpw_tp1.env) | one card |
| Inkling-2 | [3.5b tp2](recipes/hix2/inkling2/Inkling-2-Mini/hi2pack-3.5bpw_tp2.env) | TP2 |
| LFM3 | [bf16 tp1](recipes/hix2/lfm3/LFM3-Omni/bf16_tp1.env) | text/image/video/audio |

## Notes

- Common keys: `MODEL`, `SERVED_NAME`, `HOST`, `PORT`, `TP`, `MAXLEN`, `SEQS`,
  `MAXBAT`, `KV_DTYPE`, `GMEM`, `EXTRA_ARGS`, `DOCKER_ARGS`. Engine-specific
  keys follow the launcher/config names (radiance also `CARDS`, `EXTRA_YAML`,
  `CHECK=1`; hix2 also `GPUS`, `SPECULATOR`).
- Cards: vllm-rdna `HIP_VISIBLE_DEVICES`/`GPUIDS`/`PCI_BUSES`; radiance `CARDS`;
  hix2 `GPUS` (hix2's own index list, not a HIP filter).
- Docker mounts local `MODEL` read-only and passes `/dev/kfd`, `/dev/dri`,
  video/render groups, seccomp unconfined, host networking.
- Check: `./check.sh` (all recipes, both modes); `./check-upstream.sh`
  (vllm-rdna argv/env parity vs pinned fork launcher; `--tree PATH` offline).
