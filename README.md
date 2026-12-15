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

The **Recipe** column is the link and the unique bare recipe name:
`./serve.sh RECIPE=<name> MODEL=...` works, or click for the full `.env` path.

`MODEL` is required (`GGUF_DIR` too for GGUF). Bare binaries: vllm-rdna uses
`VENV` + `VLLM_TREE`; radiance uses `RADIANCE_BIN` / `RADIANCE_TREE` / PATH;
hix2 uses `HIX2_BIN` / `HIX2_TREE` / PATH. Trailing `KEY=value` overrides the
caller env, the recipe and `lib/<engine>/`. `PRINT=1` prints the plan;
`DOCKER_ARGS` adds docker flags.

Docs: [radiance GUIDE](https://github.com/opengfx1030/radiance/blob/gfx1030/docs/GUIDE.md) ·
[hix2 MANUAL](https://github.com/BlivionIaG/hix2/blob/main/docs/MANUAL.md) ·
[vllm-rdna serving](https://github.com/opengfx1030/vllm-rdna/blob/rdna_extras/docs/rdna/serving.md).

## vllm-rdna

| Model | Use case | Recipe |
| --- | --- | --- |
| Qwen3.8-Flash-Next | 4 GPUs, plain decode | [awq-w4a16_tp4_mtp0](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp0.env) |
| Qwen3.8-Flash-Next | 4 GPUs, tool/reasoning parsers, 6 seqs | [awq-w4a16_tp4_mtp0_agentic](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp0_agentic.env) |
| Qwen3.8-Flash-Next | 4 GPUs, MTP2, W4A8 prefill | [awq-w4a16_tp4_mtp2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp2.env) |
| Qwen3.8-Flash-Next | 4 GPUs, DFlash2 drafter | [awq-w4a16_tp4_mtp2_dflash2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp2_dflash2.env) |
| Qwen3.8-Flash-Next | 4 GPUs, LeapQuant GDN state | [awq-w4a16_tp4_mtp2_leapquant](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp2_leapquant.env) |
| Qwen3.8-Flash-Next | 8 GPUs, TP4 × PP2, long context | [awq-w4a16_tp4_pp2_mtp2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_pp2_mtp2.env) |
| Qwen3.8-Flash-Next | 8 GPUs, TP8 / EP8 | [awq-w4a16_tp8_mtp2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp8_mtp2.env) |
| Qwen3.8-Flash-Next | 3 GPUs, text only | [awq-w4a16_tp1_pp3](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp1_pp3.env) |
| Qwen3.8-Flash-Next | 3 GPUs, text only, MTP2 | [awq-w4a16_tp1_pp3_mtp2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp1_pp3_mtp2.env) |
| Qwen3.8-Flash-Next | 4 GPUs, INT8 W8A8 prefill, MTP2 | [w4a16-w8a8_tp4_mtp2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/w4a16-w8a8_tp4_mtp2.env) |
| Qwen3.8-Flash-Next | 4 GPUs, MTP4 adaptive | [w4a16-w8a8_tp4_mtp4_adaptive](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/w4a16-w8a8_tp4_mtp4_adaptive.env) |
| Qwen3.8-Flash-Next | 4 GPUs, INT8 KV, Rust frontend | [w4a16-w8a8_tp4_rust](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/w4a16-w8a8_tp4_rust.env) |
| Qwen3.8-Flash-Next | 2 GPUs, MoE offload, Rust | [w4a16-w8a8_tp2_offload_rust](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/w4a16-w8a8_tp2_offload_rust.env) |
| Qwen3.8-Flash-Next | 4 GPUs, EXL3, agentic parsers | [exl3_tp4_mtp0](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/exl3_tp4_mtp0.env) |
| Qwen3.8-Flash-Next | 4 GPUs, FITQ, UVA int8 PLE | [fitq_tp4_mtp0](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/fitq_tp4_mtp0.env) |
| Qwen3.8-Flash-Next | 4 GPUs, FITQ + DFlash2 | [fitq_tp4_mtp2_dflash2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/fitq_tp4_mtp2_dflash2.env) |
| Qwen3.8-Flash-Next | 4 GPUs, GGUF Q4_K_XL, 32K text | [gguf-q4_k_xl_tp4_mtp0](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/gguf-q4_k_xl_tp4_mtp0.env) |
| Qwen4-35B-A3B | 4 GPUs, BF16→FP16, vision | [bf16_tp4_mtp0](recipes/vllm-rdna/qwen4exp/Qwen4-35B-A3B/bf16_tp4_mtp0.env) |
| Qwen4-35B-A3B | 4 GPUs, BF16→FP16, MTP2, vision | [bf16_tp4_mtp2](recipes/vllm-rdna/qwen4exp/Qwen4-35B-A3B/bf16_tp4_mtp2.env) |
| Qwen4-35B-A3B | 1 GPU, HI2 4 bpw, vision | [hi2-4.0bpw_tp1](recipes/vllm-rdna/qwen4exp/Qwen4-35B-A3B/hi2-4.0bpw_tp1.env) |
| Qwen4-35B-A3B | 2 GPUs, HI2 4 bpw, vision | [hi2-4.0bpw_tp2](recipes/vllm-rdna/qwen4exp/Qwen4-35B-A3B/hi2-4.0bpw_tp2.env) |
| Qwen3.8-27B | 4 GPUs, W4A16 + W4A8 prefill | [awq-int4_tp4](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp4.env) |
| Qwen3.8-27B | 2 GPUs, W4A16 | [awq-int4_tp2_w4a16](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp2_w4a16.env) |
| Qwen3.8-27B | 2 GPUs, W4A8 prefill | [awq-int4_tp2_w4a8](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp2_w4a8.env) |
| Qwen3.8-27B | 2 GPUs, W8A8 prefill, 128K | [awq-int4_tp2_w8a8](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp2_w8a8.env) |
| Qwen3.8-27B | 2 GPUs, MTP2, INT4 KV, Rust | [awq-int4_tp2_rust](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp2_rust.env) |
| Qwen3.8-27B | 1 GPU, MTP2, INT4 KV, Rust | [awq-int4_tp1_rust](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp1_rust.env) |
| Qwen3.8-27B | 2 GPUs, breakable graphs | [awq-int4_tp2_breakable](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp2_breakable.env) |
| Qwen3.8-27B | 2 GPUs, HI2 3 bpw, throughput | [hi2-3.0bpw_tp2](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/hi2-3.0bpw_tp2.env) |
| Qwen3.8-27B | 2 GPUs, HI2 3 bpw, MTP2, ≤4 reqs | [hi2-3.0bpw_tp2_mtp2](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/hi2-3.0bpw_tp2_mtp2.env) |
| Qwen3.8-27B | 1 GPU, HI2 3 bpw, MTP2, Rust | [hi2-3.0bpw_tp1_rust](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/hi2-3.0bpw_tp1_rust.env) |
| Qwen3.8-27B | 4 GPUs, EXL3, 20K context | [exl3-3.0bpw_tp4](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/exl3-3.0bpw_tp4.env) |
| Inkling-2-Mini | 1 GPU, HI2 3.51 bpw, 262K | [hi2-3.51bpw_tp1](recipes/vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp1.env) |
| Inkling-2-Mini | 1 GPU, DSpark 7/2, 194K | [hi2-3.51bpw_tp1_dspark](recipes/vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp1_dspark.env) |
| Inkling-2-Mini | 1 GPU, DSpark adaptive, Rust | [hi2-3.51bpw_tp1_rust](recipes/vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp1_rust.env) |
| Inkling-2-Mini | 2 GPUs, DSpark 7/2, 760K | [hi2-3.51bpw_tp2](recipes/vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp2.env) |
| Inkling-2-Mini | 2 GPUs, DSpark 7/2, Rust | [hi2-3.51bpw_tp2_rust](recipes/vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp2_rust.env) |
| Inkling-2-Mini | 8 GPUs, DSpark adaptive, Rust | [hi2-3.51bpw_tp8_rust](recipes/vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp8_rust.env) |
| Inkling-2-Mini | 1 GPU, NVFP4+MXFP8, 194K | [nvfp4-mxfp8_tp1](recipes/vllm-rdna/inkling2/Inkling-2-Mini/nvfp4-mxfp8_tp1.env) |
| Inkling-2-Mini | 1 GPU, NVFP4, DSpark 7/2 | [nvfp4-mxfp8_tp1_dspark](recipes/vllm-rdna/inkling2/Inkling-2-Mini/nvfp4-mxfp8_tp1_dspark.env) |
| Inkling-2-Mini | 1 GPU, MoE offload, 16 GiB cards | [nvfp4-mxfp8_tp1_offload](recipes/vllm-rdna/inkling2/Inkling-2-Mini/nvfp4-mxfp8_tp1_offload.env) |
| Inkling-2-Mini | 2 GPUs, NVFP4, DSpark 7/2, 760K | [nvfp4-mxfp8_tp2](recipes/vllm-rdna/inkling2/Inkling-2-Mini/nvfp4-mxfp8_tp2.env) |
| Inkling-2-Mini | 4 GPUs, NVFP4, DSpark 7/2, 1M context | [nvfp4-mxfp8_tp4](recipes/vllm-rdna/inkling2/Inkling-2-Mini/nvfp4-mxfp8_tp4.env) |
| DeepSeek-V4-Flash | 4 GPUs, fp8 KV, MXFP4 experts, 32K | [k128-fp8-mxfp4_tp4](recipes/vllm-rdna/deepseek-v4/DeepSeek-V4-Flash/k128-fp8-mxfp4_tp4.env) |
| Hy4-Flash | 4 GPUs, HI2 3.5 bpw, DFly, Rust | [hi2-3.5bpw_tp4_rust](recipes/vllm-rdna/hy4/Hy4-Flash/hi2-3.5bpw_tp4_rust.env) |

## radiance

| Model | Use case | Recipe |
| --- | --- | --- |
| Qwen3.8-Flash-Next | 4 cards, IQR-V4, i8 KV, MTP3 | [iqr-v4_tp4](recipes/radiance/qwen4exp/Qwen3.8-Flash-Next/iqr-v4_tp4.env) |
| Qwen3.8-Flash-Next | 4 cards, IQR-V4, i4r KV | [iqr-v4_tp4_i4r](recipes/radiance/qwen4exp/Qwen3.8-Flash-Next/iqr-v4_tp4_i4r.env) |
| Qwen4-35B-A3B | 4 cards, IQ8R, i8 KV | [iq8r_tp4](recipes/radiance/qwen4exp/Qwen4-35B-A3B/iq8r_tp4.env) |
| Qwen3.8-27B | 2 cards, IQ8R + DFlash2 | [iq8r-dflash_tp2](recipes/radiance/qwen3.5/Qwen3.8-27B/iq8r-dflash_tp2.env) |
| Inkling-2-Mini | 1 card, IQR-V4 | [iqr-v4_tp1](recipes/radiance/inkling2/Inkling-2-Mini/iqr-v4_tp1.env) |

## hix2

| Model | Use case | Recipe |
| --- | --- | --- |
| Qwen3.8-Flash-Next | 4 GPUs, HI2 3.9 bpw, int8 KV, spec auto | [hi2pack-3.9bpw_tp4](recipes/hix2/qwen4exp/Qwen3.8-Flash-Next/hi2pack-3.9bpw_tp4.env) |
| Qwen4-35B-A3B | 1 GPU, HI2 4.0 bpw | [hi2pack-4.0bpw_tp1](recipes/hix2/qwen4exp/Qwen4-35B-A3B/hi2pack-4.0bpw_tp1.env) |
| Qwen4-35B-A3B | 4 GPUs, HI2 4.0 bpw | [hi2pack-4.0bpw_tp4](recipes/hix2/qwen4exp/Qwen4-35B-A3B/hi2pack-4.0bpw_tp4.env) |
| Inkling-2-Mini | 1 GPU, HI2 3.5 bpw | [hi2pack-3.5bpw_tp1](recipes/hix2/inkling2/Inkling-2-Mini/hi2pack-3.5bpw_tp1.env) |
| Inkling-2-Mini | 2 GPUs, HI2 3.5 bpw | [hi2pack-3.5bpw_tp2](recipes/hix2/inkling2/Inkling-2-Mini/hi2pack-3.5bpw_tp2.env) |
| LFM3-Omni | 1 GPU, bf16 | [bf16_tp1](recipes/hix2/lfm3/LFM3-Omni/bf16_tp1.env) |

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
