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

By default this creates the CUDA 12 compatible vLLM environment:

```bash
~/venvs/vllm-cu124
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
QUANTIZATION=awq_marlin
GUIDED_DECODING_BACKEND=xgrammar
PORT=8000
MAX_MODEL_LEN=8192
GPU_MEMORY_UTILIZATION=0.90
```

Fallback example:

```bash
MODEL_NAME=Qwen/Qwen2.5-14B-Instruct \
SERVED_MODEL_NAME=Qwen/Qwen2.5-14B-Instruct \
QUANTIZATION= \
VLLM_API_KEY=change-this-internal-token \
bash infra/local-model/start-vllm-direct.sh
```

## Version Notes

The school container currently reports CUDA 12.6 with an RTX A6000. The install script therefore pins a CUDA 12 friendly stack:

```text
vllm==0.6.6.post1
torch==2.5.1
transformers==4.47.1
tokenizers>=0.21,<0.22
xgrammar==0.1.23
```

It also patches vLLM's xgrammar adapter so OpenAI `response_format: { "type": "json_object" }` works with the installed xgrammar wheel. Without this patch the server can start, but JSON-guided smoke requests may crash the engine.

## Health Check

```bash
curl -H "Authorization: Bearer $VLLM_API_KEY" \
  http://localhost:8000/v1/models
```

In the current code-server setup, direct LAN access to port `8000` may be blocked. If so, use the code-server proxy from another machine:

```bash
http://<A6000_INTERNAL_IP>:40005/proxy/8000/v1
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
