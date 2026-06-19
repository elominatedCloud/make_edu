# Direct vLLM Local Model Server

This directory is for the current school A6000 setup where the runtime is already inside a container. It does not use Docker Compose.

Use this from VS Code Web/code-server on the GPU machine. The integrated terminal is the intended control surface for installing vLLM, starting the model server, watching logs, and running the smoke test.

## Hardware Target

- GPU: NVIDIA RTX A6000 48GB
- Runtime: Ubuntu/Python/CUDA container with access to `nvidia-smi`
- First model: `Qwen/Qwen2.5-32B-Instruct-AWQ`
- Fallback model: `Qwen/Qwen2.5-14B-Instruct`

## Install

```bash
bash infra/local-model/install-vllm-direct.sh
```

By default this creates:

```bash
~/venvs/vllm
```

Override it if needed:

```bash
VENV_DIR=/path/to/venv bash infra/local-model/install-vllm-direct.sh
```

## Start Server

```bash
VLLM_API_KEY=change-this-internal-token \
bash infra/local-model/start-vllm-direct.sh
```

Defaults:

```bash
MODEL_NAME=Qwen/Qwen2.5-32B-Instruct-AWQ
SERVED_MODEL_NAME=$MODEL_NAME
PORT=8000
MAX_MODEL_LEN=8192
GPU_MEMORY_UTILIZATION=0.90
```

Fallback example:

```bash
MODEL_NAME=Qwen/Qwen2.5-14B-Instruct \
SERVED_MODEL_NAME=Qwen/Qwen2.5-14B-Instruct \
VLLM_API_KEY=change-this-internal-token \
bash infra/local-model/start-vllm-direct.sh
```

## Health Check

```bash
curl -H "Authorization: Bearer $VLLM_API_KEY" \
  http://localhost:8000/v1/models
```

## Smoke Test

From the repository root:

```bash
ADAPTIVE_MODEL_BASE_URL=http://localhost:8000/v1 \
ADAPTIVE_MODEL_NAME=Qwen/Qwen2.5-32B-Instruct-AWQ \
ADAPTIVE_MODEL_API_KEY=$VLLM_API_KEY \
node scripts/adaptive-model-smoke.mjs
```

The script checks that the OpenAI-compatible endpoint returns a parseable JSON question with options and a valid `correctIndex`.

## Network Safety

Bind is `0.0.0.0` so the internal network can reach the server. Keep it inside a trusted LAN/VPN or place a token-gated reverse proxy in front. Do not publish this port directly to the public internet.
