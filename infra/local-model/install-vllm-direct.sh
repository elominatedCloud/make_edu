#!/usr/bin/env bash
set -Eeuo pipefail

VENV_DIR="${VENV_DIR:-$HOME/venvs/vllm-cu124}"
PYTHON_BIN="${PYTHON_BIN:-python3}"
VLLM_VERSION="${VLLM_VERSION:-0.6.6.post1}"
TRANSFORMERS_VERSION="${TRANSFORMERS_VERSION:-4.47.1}"
XGRAMMAR_VERSION="${XGRAMMAR_VERSION:-0.1.23}"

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

echo "[install] installing CUDA 12 compatible vLLM stack"
python -m pip install \
  "vllm==$VLLM_VERSION" \
  "openai<2" \
  "transformers==$TRANSFORMERS_VERSION" \
  "tokenizers>=0.21,<0.22" \
  "huggingface-hub<1.0" \
  "xgrammar==$XGRAMMAR_VERSION"

echo "[install] patching vLLM xgrammar adapter"
python - <<'PY'
from pathlib import Path

path = Path(__import__("vllm").__file__).resolve().parent / "model_executor/guided_decoding/xgrammar_decoding.py"
text = path.read_text()
old = '''                tokenizer_info = xgr.TokenizerInfo._create_from_handle(
                    xgr_core.TokenizerInfo.from_huggingface(
                        config_data.encoded_vocab, config_data.backend_str,
                        config.vocab_size, config_data.stop_token_ids))
'''
new = '''                metadata = xgr.TokenizerInfo._detect_metadata_from_hf(
                    config_data.backend_str)
                tokenizer_info = xgr.TokenizerInfo(
                    config_data.encoded_vocab,
                    vocab_type=metadata["vocab_type"],
                    vocab_size=config.vocab_size,
                    stop_token_ids=config_data.stop_token_ids,
                    add_prefix_space=metadata["add_prefix_space"])
'''
if old in text:
    path.write_text(text.replace(old, new))
    print(f"patched={path}")
elif new in text:
    print(f"already_patched={path}")
else:
    raise SystemExit(f"xgrammar patch target not found in {path}")
PY

echo "[install] verifying runtime"
python - <<'PY'
import importlib.metadata as md

for pkg in ("vllm", "torch", "transformers", "tokenizers", "xgrammar", "openai"):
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
