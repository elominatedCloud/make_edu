# make_edu

Minimal public bundle for running the 2Planner adaptive-question local model smoke test on a school A6000 machine.

This repository intentionally contains only the files needed for the local model path:

- `infra/local-model/`: direct vLLM setup and launch scripts
- `scripts/adaptive-model-smoke.mjs`: OpenAI-compatible JSON contract smoke test
- `.env.local-model.example`: app/server environment example

Excluded on purpose:

- the full 2Planner application
- database migrations, backup API routes, Supabase scripts, build logs, and private app configuration
- Docker Compose files, because the current target environment is already a container and should run the model directly

## Recommended Model

For a single RTX A6000 48GB, start with:

```bash
Qwen/Qwen2.5-32B-Instruct-AWQ
```

Why this one:

- 32B FP16/BF16 is too large for a comfortable single-A6000 setup.
- 32B AWQ uses 4-bit quantization, so it makes better use of the GPU while still being realistic on 48GB.
- If it fails because of memory, driver, or vLLM compatibility, fall back to:

```bash
Qwen/Qwen2.5-14B-Instruct
```

## Quick Start

Open the repository in the A6000 machine's VS Code Web/code-server workspace, then use the integrated terminal:

```bash
cd make_edu

bash infra/local-model/install-vllm-direct.sh

VLLM_API_KEY=change-this-internal-token \
bash infra/local-model/start-vllm-direct.sh
```

The install script pins the CUDA 12 compatible stack that was verified on the school container:

```text
vllm==0.6.6.post1
torch==2.5.1
transformers==4.47.1
xgrammar==0.1.23
```

It also patches vLLM's xgrammar adapter so JSON `response_format` requests work.

In another shell:

```bash
ADAPTIVE_MODEL_BASE_URL=http://localhost:8000/v1 \
ADAPTIVE_MODEL_NAME=Qwen/Qwen2.5-32B-Instruct-AWQ \
ADAPTIVE_MODEL_API_KEY=change-this-internal-token \
node scripts/adaptive-model-smoke.mjs
```

If you need to test from another machine on the same internal network:

```bash
ADAPTIVE_MODEL_BASE_URL=http://<A6000_INTERNAL_IP>:8000/v1
```

If direct port `8000` is not exposed from the container, use the code-server proxy:

```bash
ADAPTIVE_MODEL_BASE_URL=http://<A6000_INTERNAL_IP>:40005/proxy/8000/v1
```

Do not expose the vLLM/Ollama endpoint directly to the public internet.

## Local App Env

For the 2Planner app/server side:

```bash
ADAPTIVE_MODEL_PROVIDER=local
ADAPTIVE_MODEL_BASE_URL=http://<A6000_INTERNAL_IP>:40005/proxy/8000/v1
ADAPTIVE_MODEL_NAME=Qwen/Qwen2.5-32B-Instruct-AWQ
ADAPTIVE_MODEL_API_KEY=change-this-internal-token
```

The model endpoint must be reachable from the server process that calls the adaptive-question API.

## VS Code Web Workflow

Recommended layout on the school GPU container:

```bash
~/Desktop/make_edu
~/Desktop/2planner
```

Use VS Code Web/code-server to open `~/Desktop/make_edu` when operating the model server. Keep the terminal, logs, and smoke test in that workspace:

```bash
# Terminal 1: install once
bash infra/local-model/install-vllm-direct.sh

# Terminal 2: run server
VLLM_API_KEY=change-this-internal-token \
bash infra/local-model/start-vllm-direct.sh

# Terminal 3: test endpoint
ADAPTIVE_MODEL_BASE_URL=http://localhost:8000/v1 \
ADAPTIVE_MODEL_NAME=Qwen/Qwen2.5-32B-Instruct-AWQ \
ADAPTIVE_MODEL_API_KEY=change-this-internal-token \
node scripts/adaptive-model-smoke.mjs
```

Then point the main app in `~/Desktop/2planner` at this model endpoint through its server-side env values.
