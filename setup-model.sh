#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
model_dir="${HOME}/.local/share/tr-subtitle"
model_file="${model_dir}/opus-mt-tc-big-en-tr-q8_0.gguf"
model_url="https://huggingface.co/cstr/opus-mt-tc-big-en-tr-GGUF/resolve/main/opus-mt-tc-big-en-tr-q8_0.gguf"
whisper_model="base"
mkdir -p "$model_dir"

is_termux=false
case "${PREFIX:-}" in
  /data/data/com.termux/files/usr|/data/user/0/com.termux/files/usr) is_termux=true ;;
esac

if "$is_termux"; then
  if ! command -v pkg >/dev/null 2>&1; then
    echo "Termux algılandı ancak pkg komutu bulunamadı." >&2
    exit 1
  fi

  echo "Termux bağımlılıkları kuruluyor…"
  # Keep Termux libraries in sync; partial package upgrades can leave FFmpeg
  # linked against a newer shared library than the installed runtime provides.
  pkg upgrade -y
  pkg install -y python python-pip python-numpy python-ctranslate2 python-onnxruntime \
    ffmpeg curl clang cmake git rust

  echo "faster-whisper ve Python bağımlılıkları kuruluyor…"
  python -m pip install --no-deps 'faster-whisper>=1.1,<2'
  python -m pip install 'huggingface-hub==0.29.3'

  # tokenizers only publishes manylinux wheels. Build it for this Android API
  # and link the extension to Termux's shared Python library.
  if ! python -c 'import tokenizers' >/dev/null 2>&1; then
    android_api_level="${ANDROID_API_LEVEL:-$(getprop ro.build.version.sdk 2>/dev/null || true)}"
    if [[ ! "$android_api_level" =~ ^[0-9]+$ ]]; then
      android_api_level=24
    fi
    python_lib="$(python -c 'import sysconfig; print(sysconfig.get_config_var("LDLIBRARY")[3:-3])')"
    ANDROID_API_LEVEL="$android_api_level" \
      RUSTFLAGS="-C link-arg=-L${PREFIX}/lib -C link-arg=-l${python_lib}" \
      python -m pip install --no-cache-dir --force-reinstall --no-deps 'tokenizers>=0.13,<1'
  fi

  crispasr_source="${model_dir}/CrispASR"
  if ! command -v crispasr >/dev/null 2>&1; then
    if [[ ! -f "${crispasr_source}/CMakeLists.txt" ]]; then
      echo "CrispASR kaynak kodu indiriliyor…"
      git clone --depth 1 https://github.com/CrispStrobe/CrispASR.git "$crispasr_source"
    fi
    echo "CrispASR çeviri aracı derleniyor (ilk kurulum telefona göre uzun sürebilir)…"
    cmake -S "$crispasr_source" -B "$crispasr_source/build" \
      -DCMAKE_BUILD_TYPE=Release -DCRISPASR_MEDIA_NDK=OFF -DGGML_OPENMP=OFF \
      -DCRISPASR_BUILD_TESTS=OFF
    cmake --build "$crispasr_source/build" --config Release -j2 --target crispasr
    install -m 755 "$crispasr_source/build/bin/crispasr" "${PREFIX}/bin/crispasr"
  fi

  echo "Whisper ${whisper_model} modeli indiriliyor ve yükleme doğrulanıyor…"
  python - "$whisper_model" <<'PY'
import sys
import types

# Termux lacks PyAV; tr-subtitle supplies FFmpeg audio decoding at runtime.
sys.modules.setdefault("av", types.ModuleType("av"))
import ctranslate2
from faster_whisper import WhisperModel

supported = ctranslate2.get_supported_compute_types("cpu")
compute_type = "int8" if "int8" in supported else "float32"
WhisperModel(sys.argv[1], device="cpu", compute_type=compute_type)
print(f"Whisper {sys.argv[1]} hazır ({compute_type}).")
PY
fi

mkdir -p "$model_dir"
if [[ -s "$model_file" ]]; then
  echo "Çeviri modeli zaten mevcut: $model_file"
else
  if ! command -v curl >/dev/null 2>&1 && ! command -v wget >/dev/null 2>&1; then
    echo "Model indirmek için curl veya wget gerekli." >&2
    exit 1
  fi
  echo "İngilizce-Türkçe OPUS-MT modeli indiriliyor (yaklaşık 250 MB)…"
  if command -v curl >/dev/null 2>&1; then
    curl -fL --retry 3 "$model_url" -o "${model_file}.part"
  else
    wget -O "${model_file}.part" "$model_url"
  fi
  mv "${model_file}.part" "$model_file"
fi

if "$is_termux"; then
  echo
  echo "Kurulum tamamlandı. Örnek kullanım:"
  echo "  ${script_dir}/tr-subtitle 'video.mkv' --copy --language en"
else
  echo "OPUS-MT modeli hazır: $model_file"
fi

# Remove the translation models superseded by OPUS-MT.
rm -f "${model_dir}/Dolphin3.0-Qwen2.5-3b-Q4_K_M.gguf" \
  "${HOME}/model-eval/qwen-turkish-grpo.Q4_K_M.gguf"
