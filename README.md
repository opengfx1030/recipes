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

Each recipe is two files beside each other:
- `<name>.env`: flat `KEY=VALUE` runtime manifest (environment, `HOST`, `PORT`,
  `TP`, `PP`, `CARDS`/`GPUS`, launcher keys). No shell syntax.
- `<name>.yaml` for vllm-rdna and radiance, or `<name>.args` for hix2: the
  engine's own config/arguments. `.yaml` files are passed to the engine with
  `--config`; `.args` is one CLI argument per line. `${KEY}` placeholders are
  filled from the manifest/caller environment.

`MODEL` is required (`GGUF_DIR` too for GGUF). Bare binaries: vllm-rdna uses
`VENV` + `VLLM_TREE`; radiance uses `RADIANCE_BIN` / `RADIANCE_TREE` / PATH;
hix2 uses `HIX2_BIN` / `HIX2_TREE` / PATH. Trailing `KEY=value` and the caller
environment override manifest keys and template placeholders. `PRINT=1` prints
the plan and rendered config; `DOCKER_ARGS` adds docker flags.

Docs: [radiance GUIDE](https://github.com/opengfx1030/radiance/blob/gfx1030/docs/GUIDE.md) ·
[hix2 MANUAL](https://github.com/BlivionIaG/hix2/blob/main/docs/MANUAL.md) ·
[vllm-rdna serving](https://github.com/opengfx1030/vllm-rdna/blob/rdna_extras/docs/rdna/serving.md).

## vllm-rdna

### Qwen3.8-Flash-Next

| Use case | Topology | Recipe |
| --- | --- | --- |
| Tool/reasoning parsers, 6 seqs, vision | TP4 | [awq-w4a16_tp4_mtp0](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp0.env) |
| MTP2, W4A8 prefill | TP4 | [awq-w4a16_tp4_mtp2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp2.env) |
| DFlash2 drafter | TP4 | [awq-w4a16_tp4_mtp2_dflash2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp2_dflash2.env) |
| LeapQuant GDN state | TP4 | [awq-w4a16_tp4_mtp2_leapquant](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_mtp2_leapquant.env) |
| Long context | TP4 × PP2 | [awq-w4a16_tp4_pp2_mtp2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp4_pp2_mtp2.env) |
| EP8 | TP8 | [awq-w4a16_tp8_mtp2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp8_mtp2.env) |
| Text only | TP1 × PP3 | [awq-w4a16_tp1_pp3](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp1_pp3.env) |
| Text only, MTP2 | TP1 × PP3 | [awq-w4a16_tp1_pp3_mtp2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/awq-w4a16_tp1_pp3_mtp2.env) |
| INT8 W8A8 prefill, MTP2 | TP4 | [w4a16-w8a8_tp4_mtp2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/w4a16-w8a8_tp4_mtp2.env) |
| MTP4 adaptive | TP4 | [w4a16-w8a8_tp4_mtp4_adaptive](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/w4a16-w8a8_tp4_mtp4_adaptive.env) |
| INT8 KV, Rust frontend | TP4 | [w4a16-w8a8_tp4_rust](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/w4a16-w8a8_tp4_rust.env) |
| MoE offload, Rust | TP2 | [w4a16-w8a8_tp2_offload_rust](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/w4a16-w8a8_tp2_offload_rust.env) |
| EXL3, agentic parsers | TP4 | [exl3_tp4_mtp0](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/exl3_tp4_mtp0.env) |
| FITQ, UVA int8 PLE | TP4 | [fitq_tp4_mtp0](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/fitq_tp4_mtp0.env) |
| FITQ + DFlash2 | TP4 | [fitq_tp4_mtp2_dflash2](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/fitq_tp4_mtp2_dflash2.env) |
| GGUF Q4_K_XL, 32K text | TP4 | [gguf-q4_k_xl_tp4_mtp0](recipes/vllm-rdna/qwen4exp/Qwen3.8-Flash-Next/gguf-q4_k_xl_tp4_mtp0.env) |

### Qwen4-35B-A3B

| Use case | Topology | Recipe |
| --- | --- | --- |
| BF16→FP16, vision | TP4 | [bf16_tp4_mtp0](recipes/vllm-rdna/qwen4exp/Qwen4-35B-A3B/bf16_tp4_mtp0.env) |
| BF16→FP16, MTP2, vision | TP4 | [bf16_tp4_mtp2](recipes/vllm-rdna/qwen4exp/Qwen4-35B-A3B/bf16_tp4_mtp2.env) |
| HI2 4 bpw, vision | TP1 | [hi2-4.0bpw_tp1](recipes/vllm-rdna/qwen4exp/Qwen4-35B-A3B/hi2-4.0bpw_tp1.env) |
| HI2 4 bpw, vision | TP2 | [hi2-4.0bpw_tp2](recipes/vllm-rdna/qwen4exp/Qwen4-35B-A3B/hi2-4.0bpw_tp2.env) |

### Qwen3.8-27B

| Use case | Topology | Recipe |
| --- | --- | --- |
| W4A16 + W4A8 prefill | TP4 | [awq-int4_tp4](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp4.env) |
| W4A16 | TP2 | [awq-int4_tp2_w4a16](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp2_w4a16.env) |
| W4A8 prefill | TP2 | [awq-int4_tp2_w4a8](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp2_w4a8.env) |
| W8A8 prefill, 128K | TP2 | [awq-int4_tp2_w8a8](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp2_w8a8.env) |
| MTP2, INT4 KV, Rust | TP2 | [awq-int4_tp2_rust](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp2_rust.env) |
| MTP2, INT4 KV, Rust | TP1 | [awq-int4_tp1_rust](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp1_rust.env) |
| Breakable graphs | TP2 | [awq-int4_tp2_breakable](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/awq-int4_tp2_breakable.env) |
| HI2 3 bpw, throughput | TP2 | [hi2-3.0bpw_tp2](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/hi2-3.0bpw_tp2.env) |
| HI2 3 bpw, MTP2, ≤4 reqs | TP2 | [hi2-3.0bpw_tp2_mtp2](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/hi2-3.0bpw_tp2_mtp2.env) |
| HI2 3 bpw, MTP2, Rust | TP1 | [hi2-3.0bpw_tp1_rust](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/hi2-3.0bpw_tp1_rust.env) |
| EXL3, 20K context | TP4 | [exl3-3.0bpw_tp4](recipes/vllm-rdna/qwen3.5/Qwen3.8-27B/exl3-3.0bpw_tp4.env) |

### Inkling-2-Mini

| Use case | Topology | Recipe |
| --- | --- | --- |
| HI2 3.51 bpw, 262K | TP1 | [hi2-3.51bpw_tp1](recipes/vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp1.env) |
| DSpark 7/2, 194K | TP1 | [hi2-3.51bpw_tp1_dspark](recipes/vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp1_dspark.env) |
| DSpark adaptive, Rust | TP1 | [hi2-3.51bpw_tp1_rust](recipes/vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp1_rust.env) |
| DSpark 7/2, 760K | TP2 | [hi2-3.51bpw_tp2](recipes/vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp2.env) |
| DSpark 7/2, Rust | TP2 | [hi2-3.51bpw_tp2_rust](recipes/vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp2_rust.env) |
| DSpark adaptive, Rust | TP8 | [hi2-3.51bpw_tp8_rust](recipes/vllm-rdna/inkling2/Inkling-2-Mini/hi2-3.51bpw_tp8_rust.env) |
| NVFP4+MXFP8, 194K | TP1 | [nvfp4-mxfp8_tp1](recipes/vllm-rdna/inkling2/Inkling-2-Mini/nvfp4-mxfp8_tp1.env) |
| NVFP4, DSpark 7/2 | TP1 | [nvfp4-mxfp8_tp1_dspark](recipes/vllm-rdna/inkling2/Inkling-2-Mini/nvfp4-mxfp8_tp1_dspark.env) |
| MoE offload, 16 GiB cards | TP1 | [nvfp4-mxfp8_tp1_offload](recipes/vllm-rdna/inkling2/Inkling-2-Mini/nvfp4-mxfp8_tp1_offload.env) |
| NVFP4, DSpark 7/2, 760K | TP2 | [nvfp4-mxfp8_tp2](recipes/vllm-rdna/inkling2/Inkling-2-Mini/nvfp4-mxfp8_tp2.env) |
| NVFP4, DSpark 7/2, 1M context | TP4 | [nvfp4-mxfp8_tp4](recipes/vllm-rdna/inkling2/Inkling-2-Mini/nvfp4-mxfp8_tp4.env) |

### DeepSeek-V4-Flash

| Use case | Topology | Recipe |
| --- | --- | --- |
| FP8 KV, MXFP4 experts, 32K | TP4 | [k128-fp8-mxfp4_tp4](recipes/vllm-rdna/deepseek-v4/DeepSeek-V4-Flash/k128-fp8-mxfp4_tp4.env) |

### Hy4-Flash

| Use case | Topology | Recipe |
| --- | --- | --- |
| HI2 3.5 bpw, DFly, Rust | TP4 | [hi2-3.5bpw_tp4_rust](recipes/vllm-rdna/hy4/Hy4-Flash/hi2-3.5bpw_tp4_rust.env) |

## radiance

### Qwen3.8-Flash-Next

| Use case | Topology | Recipe |
| --- | --- | --- |
| IQR-V4, i8 KV, MTP3 | TP4 | [iqr-v4_tp4](recipes/radiance/qwen4exp/Qwen3.8-Flash-Next/iqr-v4_tp4.env) |
| IQR-V4, i4r KV | TP4 | [iqr-v4_tp4_i4r](recipes/radiance/qwen4exp/Qwen3.8-Flash-Next/iqr-v4_tp4_i4r.env) |

### Qwen4-35B-A3B

| Use case | Topology | Recipe |
| --- | --- | --- |
| IQ8R, i8 KV | TP4 | [iq8r_tp4](recipes/radiance/qwen4exp/Qwen4-35B-A3B/iq8r_tp4.env) |

### Qwen3.8-27B

| Use case | Topology | Recipe |
| --- | --- | --- |
| IQ8R + DFlash2 | TP2 | [iq8r-dflash_tp2](recipes/radiance/qwen3.5/Qwen3.8-27B/iq8r-dflash_tp2.env) |

### Inkling-2-Mini

| Use case | Topology | Recipe |
| --- | --- | --- |
| IQR-V4 | TP1 | [iqr-v4_tp1](recipes/radiance/inkling2/Inkling-2-Mini/iqr-v4_tp1.env) |

## hix2

### Qwen3.8-Flash-Next

| Use case | Topology | Recipe |
| --- | --- | --- |
| HI2 3.9 bpw, int8 KV, spec auto | TP4 | [hi2pack-3.9bpw_tp4](recipes/hix2/qwen4exp/Qwen3.8-Flash-Next/hi2pack-3.9bpw_tp4.env) |

### Qwen4-35B-A3B

| Use case | Topology | Recipe |
| --- | --- | --- |
| HI2 4.0 bpw | TP1 | [hi2pack-4.0bpw_tp1](recipes/hix2/qwen4exp/Qwen4-35B-A3B/hi2pack-4.0bpw_tp1.env) |
| HI2 4.0 bpw | TP4 | [hi2pack-4.0bpw_tp4](recipes/hix2/qwen4exp/Qwen4-35B-A3B/hi2pack-4.0bpw_tp4.env) |

### Inkling-2-Mini

| Use case | Topology | Recipe |
| --- | --- | --- |
| HI2 3.5 bpw | TP1 | [hi2pack-3.5bpw_tp1](recipes/hix2/inkling2/Inkling-2-Mini/hi2pack-3.5bpw_tp1.env) |
| HI2 3.5 bpw | TP2 | [hi2pack-3.5bpw_tp2](recipes/hix2/inkling2/Inkling-2-Mini/hi2pack-3.5bpw_tp2.env) |

### LFM3-Omni

| Use case | Topology | Recipe |
| --- | --- | --- |
| bf16 | TP1 | [bf16_tp1](recipes/hix2/lfm3/LFM3-Omni/bf16_tp1.env) |

## Notes

- Runtime keys live in `<name>.env` (`MODEL`, `HOST`, `PORT`, `TP`, `PP`,
  `CARDS`/`GPUS`, `PLE`, env vars). Model arguments live in `<name>.yaml`
  (vllm-rdna `--config`, radiance `--config`) or `<name>.args` (hix2).
- Cards: vllm-rdna `HIP_VISIBLE_DEVICES`/`GPUIDS`/`PCI_BUSES`; radiance `CARDS`;
  hix2 `GPUS` (hix2's own index list, not a HIP filter).
- Docker mounts local `MODEL` read-only, the rendered engine config, and passes
  `/dev/kfd`, `/dev/dri`, video/render groups, seccomp unconfined, host networking.
- Check: `./check.sh` (all recipes, both modes, precedence and isolation).
