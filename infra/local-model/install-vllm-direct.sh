#!/usr/bin/env bash
set -Eeuo pipefail

VENV_DIR="${VENV_DIR:-$HOME/venvs/vllm}"
PYTHON_BIN="${PYTHON_BIN:-python3}"

echo "[install] checking GPU"
if command -v nvidia-smi >/dev/null 2>&1; then
  nvidia-smi
else
  echo "[install] WARN: nvidia-smi not found; vLLM may not be able to use the GPU." >&2
fi

echo "[install] creating venv: $VENV_DIR"
"$PYTHON_BIN" -m venv "$VENV_DIR"

# shellcheck disable=SC1091
source "$VENV_DIR/bin/activate"

echo "[install] upgrading packaging tools"
python -m pip install -U pip setuptools wheel

echo "[install] installing vLLM and OpenAI client"
python -m pip install -U vllm openai

echo "[install] verifying runtime"
python - <<'PY'
import importlib.metadata as md

for pkg in ("vllm", "torch", "transformers", "openai"):
    try:
        print(f"{pkg}=={md.version(pkg)}")
    except md.PackageNotFoundError:
        print(f"{pkg}: not installed")

try:
    import torch
    print("cuda_available=", torch.cuda.is_available())
    print("device_count=", torch.cuda.device_count())
    if torch.cuda.is_available():
        print("device_name=", torch.cuda.get_device_name(0))
except Exception as exc:
    print("torch_check_error=", repr(exc))
PY

echo "[install] done"
echo "[install] activate with: source \"$VENV_DIR/bin/activate\""

