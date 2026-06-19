#!/usr/bin/env bash
set -Eeuo pipefail

VENV_DIR="${VENV_DIR:-$HOME/venvs/vllm-cu124}"
MODEL_NAME="${MODEL_NAME:-Qwen/Qwen2.5-32B-Instruct-AWQ}"
SERVED_MODEL_NAME="${SERVED_MODEL_NAME:-$MODEL_NAME}"
HOST="${HOST:-0.0.0.0}"
PORT="${PORT:-8000}"
MAX_MODEL_LEN="${MAX_MODEL_LEN:-8192}"
GPU_MEMORY_UTILIZATION="${GPU_MEMORY_UTILIZATION:-0.90}"
QUANTIZATION="${QUANTIZATION-awq_marlin}"
GUIDED_DECODING_BACKEND="${GUIDED_DECODING_BACKEND:-xgrammar}"

if [ ! -f "$VENV_DIR/bin/activate" ]; then
  echo "[vllm] missing venv: $VENV_DIR" >&2
  echo "[vllm] run: VENV_DIR=\"$VENV_DIR\" bash infra/local-model/install-vllm-direct.sh" >&2
  exit 1
fi

# shellcheck disable=SC1091
source "$VENV_DIR/bin/activate"

SITE_PACKAGES="$(python - <<'PY'
import site
print(site.getsitepackages()[0])
PY
)"
NVIDIA_LIBS="$(find "$SITE_PACKAGES" -path '*/nvidia/*/lib' -type d -printf '%p:' 2>/dev/null || true)"
export LD_LIBRARY_PATH="${NVIDIA_LIBS}${SITE_PACKAGES}/torch/lib:${LD_LIBRARY_PATH:-}"

ARGS=(
  serve "$MODEL_NAME"
  --served-model-name "$SERVED_MODEL_NAME"
  --host "$HOST"
  --port "$PORT"
  --max-model-len "$MAX_MODEL_LEN"
  --gpu-memory-utilization "$GPU_MEMORY_UTILIZATION"
  --guided-decoding-backend "$GUIDED_DECODING_BACKEND"
)

if [ -n "$QUANTIZATION" ]; then
  ARGS+=(--quantization "$QUANTIZATION")
fi

if [ -n "${VLLM_API_KEY:-}" ]; then
  ARGS+=(--api-key "$VLLM_API_KEY")
else
  echo "[vllm] WARN: VLLM_API_KEY is empty. Use only on a private, trusted network." >&2
fi

echo "[vllm] model=$MODEL_NAME"
echo "[vllm] served_model_name=$SERVED_MODEL_NAME"
echo "[vllm] quantization=${QUANTIZATION:-none}"
echo "[vllm] guided_decoding_backend=$GUIDED_DECODING_BACKEND"
echo "[vllm] endpoint=http://$HOST:$PORT/v1"

exec vllm "${ARGS[@]}"
