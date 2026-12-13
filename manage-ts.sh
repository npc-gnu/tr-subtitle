#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
model_dir="${HOME}/.local/share/tr-subtitle"
config_dir="${HOME}/.config/tr-subtitle"
config_file="${config_dir}/config.json"
model_file="${model_dir}/opus-mt-tc-big-en-tr-q8_0.gguf"
high_ollama_model="translategemma:12b-it-q4_K_M"
datacenter_model_dir="${model_dir}/translategemma-27b-it"
datacenter_hf_model="google/translategemma-27b-it"
whisper_cpp_source="${model_dir}/whisper.cpp"
whisper_cpp_bin="${whisper_cpp_source}/build/bin/whisper-cli"
whisper_cpp_model="${model_dir}/ggml-large-v3-q5_0.bin"
whisper_cpp_model_url="https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-q5_0.bin"
whisper_cpp_model_sha1="e6e2ed78495d403bef4b7cff42ef4aaadcfea8de"
gpu_backend=""
model_url="https://huggingface.co/cstr/opus-mt-tc-big-en-tr-GGUF/resolve/main/opus-mt-tc-big-en-tr-q8_0.gguf"
mkdir -p "$model_dir" "$config_dir"

is_termux=false
case "${PREFIX:-}" in
  /data/data/com.termux/files/usr|/data/user/0/com.termux/files/usr) is_termux=true ;;
esac

get_profile() {
  python - "$config_file" <<'PY'
import json, pathlib, sys
try:
    value = json.loads(pathlib.Path(sys.argv[1]).read_text())
    profile = value.get("profile", "mid")
except (OSError, ValueError):
    profile = "mid"
print(profile if profile in {"low", "mid", "high", "datacenter"} else "mid")
PY
}

save_profile() {
  python - "$config_file" "$1" <<'PY'
import json, pathlib, sys
path = pathlib.Path(sys.argv[1])
try:
    value = json.loads(path.read_text())
except (OSError, ValueError):
    value = {}
value["profile"] = sys.argv[2]
path.parent.mkdir(parents=True, exist_ok=True)
path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n")
PY
}

select_profiles() {
  local current selected
  current="$(get_profile)"
  echo "İndirilecek profilleri seçin (low, mid, high, datacenter; boş = kurulum profili):" >&2
  read -r -p "Profiller [$current]: " selected
  selected="${selected//,/ }"
  local profile
  for profile in $selected; do
    case "$profile" in low|mid|high|datacenter) ;; *) echo "Bilinmeyen profil: $profile" >&2; return 1 ;; esac
  done
  if [[ -z "$selected" && ! -s "$model_file" ]]; then selected="$current"; fi
  read -r -p "Varsayılan profil [$current]: " current
  current="${current:-$(get_profile)}"
  case "$current" in low|mid|high|datacenter) save_profile "$current" ;; *) echo "Geçersiz varsayılan profil." >&2; return 1 ;; esac
  read -r -p "Her zaman kullanılacak FFmpeg parametreleri (boş = koru, - = temizle): " ffmpeg_args
  if [[ "$ffmpeg_args" == "-" ]]; then
    python - "$config_file" <<'PY'
import json, pathlib, sys
path=pathlib.Path(sys.argv[1]); value=json.loads(path.read_text()); value["ffmpeg_args"]=[]
path.write_text(json.dumps(value, ensure_ascii=False, indent=2)+"\n")
PY
  elif [[ -n "$ffmpeg_args" ]]; then
    python - "$config_file" "$ffmpeg_args" <<'PY'
import json, pathlib, shlex, sys
path = pathlib.Path(sys.argv[1]); value = json.loads(path.read_text())
value["ffmpeg_args"] = shlex.split(sys.argv[2])
path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n")
PY
  fi
  if [[ -n "$selected" ]]; then printf '%s\n' $selected | tr ' ' '\n' | sort -u; fi
}

configure_defaults() {
  local current ffmpeg_args existing
  current="$(get_profile)"
  read -r -p "Varsayılan profil [low/mid/high/datacenter] ($current): " selected_default
  selected_default="${selected_default:-$current}"
  case "$selected_default" in low|mid|high|datacenter) save_profile "$selected_default";; *) echo "Geçersiz profil." >&2; return 1;; esac
  existing="$(python - "$config_file" <<'PY'
import json, pathlib, sys
try:
 value=json.loads(pathlib.Path(sys.argv[1]).read_text()); print(" ".join(value.get("ffmpeg_args", [])))
except (OSError, ValueError): pass
PY
)"
  read -r -p "Her zaman kullanılacak FFmpeg parametreleri ($existing; - = temizle): " ffmpeg_args
  if [[ "$ffmpeg_args" == "-" ]]; then
    python - "$config_file" <<'PY'
import json, pathlib, sys
path=pathlib.Path(sys.argv[1]); value=json.loads(path.read_text()); value["ffmpeg_args"]=[]
path.write_text(json.dumps(value, ensure_ascii=False, indent=2)+"\n")
PY
  elif [[ -n "$ffmpeg_args" ]]; then
    python - "$config_file" "$ffmpeg_args" <<'PY'
import json, pathlib, shlex, sys
path=pathlib.Path(sys.argv[1]); value=json.loads(path.read_text())
value["ffmpeg_args"]=shlex.split(sys.argv[2])
path.write_text(json.dumps(value, ensure_ascii=False, indent=2)+"\n")
PY
  fi
}

install_dependencies() {
  if "$is_termux"; then
    command -v pkg >/dev/null || { echo "Termux pkg komutu bulunamadı." >&2; return 1; }
    if ! command -v python >/dev/null || ! command -v ffmpeg >/dev/null || ! command -v ffprobe >/dev/null \
      || ! command -v cmake >/dev/null || ! command -v clang >/dev/null || ! command -v rustc >/dev/null \
      || ! command -v git >/dev/null || { ! command -v curl >/dev/null && ! command -v wget >/dev/null; }; then
      echo "Eksik Termux paketleri kuruluyor…"
      pkg install -y python python-pip python-numpy python-ctranslate2 ffmpeg curl clang cmake git rust
    fi
    if ! python -c 'import ctranslate2, numpy' >/dev/null 2>&1; then
      pkg install -y python-numpy python-ctranslate2
    fi
    if ! python -c 'import sys,types; sys.modules.setdefault("av",types.ModuleType("av")); import faster_whisper' >/dev/null 2>&1; then
      python -m pip install --no-deps 'faster-whisper>=1.1,<2'
    fi
    if ! python -c 'import huggingface_hub' >/dev/null 2>&1; then
      python -m pip install 'huggingface-hub==0.29.3'
    fi
    if ! python -c 'import tokenizers' >/dev/null 2>&1; then
      local android_api_level python_lib
      android_api_level="${ANDROID_API_LEVEL:-$(getprop ro.build.version.sdk 2>/dev/null || true)}"
      [[ "$android_api_level" =~ ^[0-9]+$ ]] || android_api_level=24
      python_lib="$(python -c 'import sysconfig; print(sysconfig.get_config_var("LDLIBRARY")[3:-3])')"
      ANDROID_API_LEVEL="$android_api_level" RUSTFLAGS="-C link-arg=-L${PREFIX}/lib -C link-arg=-l${python_lib}" \
        python -m pip install --no-cache-dir --force-reinstall --no-deps 'tokenizers>=0.13,<1'
    fi
  else
    local missing=()
    for tool in python3 ffmpeg ffprobe cmake git; do
      command -v "$tool" >/dev/null 2>&1 || missing+=("$tool")
    done
    if ! command -v cc >/dev/null 2>&1 && ! command -v clang >/dev/null 2>&1; then missing+=("C compiler") ; fi
    if (( ${#missing[@]} )); then
      echo "Eksik sistem araçları: ${missing[*]}. README kurulum adımlarını uygulayın." >&2
      return 1
    fi
    command -v curl >/dev/null || command -v wget >/dev/null || { echo "Model indirmek için curl veya wget gerekli." >&2; return 1; }
    python3 -m pip install -r "${script_dir}/requirements.txt"
  fi
  local crispasr_source="${model_dir}/CrispASR"
  local crispasr_install
  if "$is_termux"; then crispasr_install="${PREFIX}/bin/crispasr"
  else crispasr_install="${HOME}/.local/bin/crispasr"; fi
  if ! command -v crispasr >/dev/null 2>&1 && [[ ! -x "$crispasr_install" ]]; then
    if [[ ! -f "${crispasr_source}/CMakeLists.txt" ]]; then
      # CrispASR depends on ggml as a Git submodule. Clone it recursively so
      # CMake has the source tree it expects on a fresh desktop install.
      git clone --depth 1 --recurse-submodules --shallow-submodules \
        https://github.com/CrispStrobe/CrispASR.git "$crispasr_source"
    fi
    # Also repair clones created by older versions of this manager, where the
    # top-level repository exists but its submodules were never initialized.
    git -C "$crispasr_source" submodule update --init --recursive --depth 1
    cmake -S "$crispasr_source" -B "$crispasr_source/build" -DCMAKE_BUILD_TYPE=Release \
      -DCRISPASR_MEDIA_NDK=OFF -DGGML_OPENMP="$([[ "$is_termux" == true ]] && echo OFF || echo ON)" \
      -DCRISPASR_BUILD_TESTS=OFF -DCRISPASR_BUILD_EXAMPLES=ON
    cmake --build "$crispasr_source/build" --config Release -j"$(nproc 2>/dev/null || echo 2)" --target crispasr-cli
    mkdir -p "$(dirname -- "$crispasr_install")"
    install -m 755 "$crispasr_source/build/bin/crispasr" "$crispasr_install"
  fi
}

install_opus() {
  [[ -s "$model_file" ]] && { echo "OPUS modeli zaten yüklü."; return; }
  echo "OPUS-MT modeli indiriliyor (yaklaşık 250 MB)…"
  if command -v curl >/dev/null 2>&1; then curl -fL --retry 3 "$model_url" -o "${model_file}.part"
  else wget -O "${model_file}.part" "$model_url"; fi
  mv "${model_file}.part" "$model_file"
}

install_high_translator() {
  local available_mb
  if "$is_termux"; then
    echo "TranslateGemma high profili bu aşamada Termux'ta desteklenmiyor; GPU destekli Ollama ile Linux masaüstü gerekir." >&2
    return 1
  fi
  if ! command -v ollama >/dev/null 2>&1; then
    echo "Ollama bulunamadı. Ollama'yı CUDA, ROCm veya Vulkan GPU backend'lerinden biriyle kurun." >&2
    return 1
  fi
  if ! python3 -c 'import urllib.request; urllib.request.urlopen("http://127.0.0.1:11434/api/version", timeout=3)' >/dev/null 2>&1; then
    echo "Ollama servisi çalışmıyor. Arch'ta 'sudo systemctl enable --now ollama' çalıştırın." >&2
    return 1
  fi
  available_mb="$(df -Pm "$HOME" | awk 'NR == 2 {print $4}')"
  if [[ ! "$available_mb" =~ ^[0-9]+$ ]] || (( available_mb < 9000 )); then
    echo "TranslateGemma 12B Q4_K_M indirmesi için en az 9 GB boş disk gerekli (şu an ${available_mb:-?} MB)." >&2
    return 1
  fi
  if ollama show "$high_ollama_model" >/dev/null 2>&1; then
    echo "Ollama TranslateGemma modeli zaten yüklü."
  else
    echo "TranslateGemma 12B Q4_K_M modeli Ollama'ya indiriliyor (yaklaşık 8.1 GB)…"
    ollama pull "$high_ollama_model"
  fi
  ollama show "$high_ollama_model" >/dev/null \
    || { echo "Ollama TranslateGemma modelini doğrulayamadı." >&2; return 1; }
  echo "TranslateGemma Ollama model deposunda doğrulandı; GPU kullanımı ilk çeviride ayrıca denetlenecek."
}

install_datacenter_translator() {
  local available_mb
  if "$is_termux"; then
    echo "TranslateGemma 27B datacenter profili Termux'ta desteklenmiyor; CUDA/ROCm destekli Linux masaüstü gerekir." >&2
    return 1
  fi
  if ! python3 -c 'import torch' >/dev/null 2>&1; then
    echo "Datacenter profili için uygun donanıma göre CUDA veya ROCm destekli PyTorch kurulmalı; ardından kurulumu yeniden çalıştırın." >&2
    return 1
  fi
  if ! python3 -c 'import torch,sys; sys.exit(0 if torch.cuda.is_available() else 1)' >/dev/null 2>&1; then
    echo "PyTorch şu anda kullanılabilir bir CUDA/ROCm GPU görmüyor; GPU'lu PyTorch ortamını etkinleştirip kurulumu yeniden çalıştırın." >&2
    return 1
  fi
  python3 -m pip install 'transformers>=4.50,<6' 'accelerate>=1' huggingface_hub
  available_mb="$(df -Pm "$model_dir" | awk 'NR == 2 {print $4}')"
  if [[ ! -f "${datacenter_model_dir}/config.json" ]] \
    && { [[ ! "$available_mb" =~ ^[0-9]+$ ]] || (( available_mb < 60000 )); }; then
    echo "TranslateGemma 27B BF16 ağırlıkları için yaklaşık 55 GB; en az 60 GB boş alan gerekli (şu an ${available_mb:-?} MB)." >&2
    return 1
  fi
  if [[ -f "${datacenter_model_dir}/config.json" ]]; then
    echo "TranslateGemma 27B model dosyaları zaten kurulu."
    return
  fi
  echo "TranslateGemma 27B modeli Hugging Face'ten indiriliyor (yaklaşık 55 GB)…"
  python3 - "$datacenter_hf_model" "$datacenter_model_dir" <<'PY'
import sys
from huggingface_hub import snapshot_download

try:
    snapshot_download(repo_id=sys.argv[1], local_dir=sys.argv[2])
except Exception as exc:
    print("Model erişimi için Hugging Face'te Gemma kullanım koşullarını kabul edin ve 'hf auth login' ile giriş yapın.", file=sys.stderr)
    print(f"İndirme başarısız oldu: {exc}", file=sys.stderr)
    raise SystemExit(1)
PY
}

select_whisper_gpu_backend() {
  local requested="${TR_SUBTITLE_GPU_BACKEND:-auto}"
  case "$requested" in
    auto)
      if command -v nvcc >/dev/null 2>&1; then gpu_backend=cuda
      elif command -v hipcc >/dev/null 2>&1; then gpu_backend=rocm
      elif command -v glslc >/dev/null 2>&1; then gpu_backend=vulkan
      else
        echo "CUDA (nvcc), ROCm (hipcc) veya Vulkan (glslc) geliştirme araçları bulunamadı." >&2
        echo "GPU backend araçlarını kurun veya TR_SUBTITLE_GPU_BACKEND=cuda|rocm|vulkan seçin." >&2
        return 1
      fi
      ;;
    cuda) command -v nvcc >/dev/null 2>&1 || { echo "CUDA seçildi ancak nvcc bulunamadı." >&2; return 1; }; gpu_backend=cuda ;;
    rocm) command -v hipcc >/dev/null 2>&1 || { echo "ROCm seçildi ancak hipcc bulunamadı." >&2; return 1; }; gpu_backend=rocm ;;
    vulkan) command -v glslc >/dev/null 2>&1 || { echo "Vulkan seçildi ancak glslc bulunamadı." >&2; return 1; }; gpu_backend=vulkan ;;
    *) echo "Geçersiz TR_SUBTITLE_GPU_BACKEND: $requested (auto|cuda|rocm|vulkan)." >&2; return 1 ;;
  esac
  echo "$gpu_backend"
}

install_high_whisper_gpu() {
  local available_mb
  if "$is_termux"; then
    echo "Whisper GPU high profili Termux'ta desteklenmiyor; Linux masaüstü gerekir." >&2
    return 1
  fi
  gpu_backend="$(select_whisper_gpu_backend)" || return 1
  for tool in git cmake curl sha1sum; do
    command -v "$tool" >/dev/null 2>&1 || { echo "Whisper GPU derlemesi için '$tool' gerekli." >&2; return 1; }
  done
  available_mb="$(df -Pm "$model_dir" | awk 'NR == 2 {print $4}')"
  if [[ ! "$available_mb" =~ ^[0-9]+$ ]] || (( available_mb < 1800 )); then
    echo "Whisper large-v3 Q5_0 için en az 1.8 GB boş alan gerekli (şu an ${available_mb:-?} MB)." >&2
    return 1
  fi
  if [[ ! -f "${whisper_cpp_source}/CMakeLists.txt" ]]; then
    rm -rf "$whisper_cpp_source"
    git clone --depth 1 --recurse-submodules --shallow-submodules \
      https://github.com/ggml-org/whisper.cpp.git "$whisper_cpp_source"
  else
    git -C "$whisper_cpp_source" submodule update --init --recursive --depth 1
  fi
  local -a backend_options=(-DGGML_CUDA=OFF -DGGML_HIP=OFF -DGGML_VULKAN=OFF)
  case "$gpu_backend" in
    cuda) backend_options+=(-DGGML_CUDA=ON) ;;
    rocm)
      backend_options+=(-DGGML_HIP=ON)
      if command -v rocminfo >/dev/null 2>&1; then
        local amd_targets
        amd_targets="$(rocminfo 2>/dev/null | grep -oE 'gfx[0-9a-z]+' | sort -u | paste -sd ';' - || true)"
        [[ -z "$amd_targets" ]] || backend_options+=("-DAMDGPU_TARGETS=$amd_targets")
      fi
      ;;
    vulkan) backend_options+=(-DGGML_VULKAN=ON) ;;
  esac
  echo "whisper.cpp $gpu_backend backend'i ile derleniyor…"
  cmake -S "$whisper_cpp_source" -B "${whisper_cpp_source}/build" \
    "${backend_options[@]}" -DCMAKE_BUILD_TYPE=Release
  cmake --build "${whisper_cpp_source}/build" --config Release \
    --parallel "$(nproc 2>/dev/null || echo 2)" --target whisper-cli
  [[ -x "$whisper_cpp_bin" ]] || { echo "Whisper GPU çalıştırıcısı derlenemedi." >&2; return 1; }
  if [[ ! -s "$whisper_cpp_model" ]] || [[ "$(sha1sum "$whisper_cpp_model" | awk '{print $1}')" != "$whisper_cpp_model_sha1" ]]; then
    echo "Whisper large-v3 Q5_0 modeli indiriliyor (yaklaşık 1.1 GB)…"
    curl -fL -C - --retry 3 --connect-timeout 30 "$whisper_cpp_model_url" -o "${whisper_cpp_model}.part"
    printf '%s  %s\n' "$whisper_cpp_model_sha1" "${whisper_cpp_model}.part" | sha1sum -c - \
      || { rm -f "${whisper_cpp_model}.part"; echo "Whisper Q5_0 model özeti doğrulanamadı." >&2; return 1; }
    mv "${whisper_cpp_model}.part" "$whisper_cpp_model"
  fi
  python3 - "$config_file" "$gpu_backend" <<'PY'
import json, pathlib, sys
path = pathlib.Path(sys.argv[1])
try:
    config = json.loads(path.read_text())
except (OSError, ValueError):
    config = {}
config["gpu_backend"] = sys.argv[2]
path.write_text(json.dumps(config, ensure_ascii=False, indent=2) + "\n")
PY
  echo "Whisper large-v3 Q5_0 ve $gpu_backend çalıştırıcısı doğrulandı."
}

remove_profile() {
  local selected profile model
  read -r -p "Kaldırılacak profil(ler) [low/mid/high/datacenter]: " selected
  selected="${selected//,/ }"
  for profile in $selected; do
    case "$profile" in
      low|mid|high|datacenter)
        echo "$profile profili kullanılıyor: Whisper $(case "$profile" in low) echo base;; mid) echo medium;; high|datacenter) echo large-v3;; esac), çeviri $(case "$profile" in low|mid) echo OPUS-MT;; high) echo TranslateGemma-12B-Ollama;; datacenter) echo TranslateGemma-27B-Hugging-Face;; esac)."
        ;;
      *) echo "Bilinmeyen profil: $profile" >&2; return 1 ;;
    esac
  done
  if [[ " $selected " == *" low "* || " $selected " == *" mid "* ]]; then
    read -r -p "Paylaşılan OPUS modelini kaldır? [e/H] " answer
    if [[ "$answer" =~ ^[Ee]$ ]]; then rm -f "$model_file"; fi
  fi
  read -r -p "Seçili profillerin Whisper önbelleğini de kaldır? [e/H] " answer
  if [[ "$answer" =~ ^[Ee]$ ]]; then
    for profile in $selected; do
      case "$profile" in low) model=base;; mid) model=medium;; high) model=large-v3;; datacenter) model="";; esac
      [[ -z "$model" ]] || rm -rf "${HOME}/.cache/huggingface/hub/models--Systran--faster-whisper-${model}"
    done
  fi
  if [[ " $selected " == *" high "* || " $selected " == *" datacenter "* ]]; then
    read -r -p "Whisper GPU large-v3 Q5_0 modelini ve derlemesini de kaldır? [e/H] " answer
    if [[ "$answer" =~ ^[Ee]$ ]]; then rm -rf "$whisper_cpp_source" "$whisper_cpp_model"; fi
  fi
  if [[ " $selected " == *" high "* ]] && command -v ollama >/dev/null 2>&1; then
    read -r -p "TranslateGemma Ollama modelini de kaldır? [e/H] " answer
    if [[ "$answer" =~ ^[Ee]$ ]]; then ollama rm "$high_ollama_model"; fi
  fi
  if [[ " $selected " == *" datacenter "* ]]; then
    read -r -p "TranslateGemma 27B model klasörünü de kaldır? [e/H] " answer
    if [[ "$answer" =~ ^[Ee]$ ]]; then rm -rf "$datacenter_model_dir"; fi
  fi
}

interactive_menu() {
  while true; do
    echo
    echo "manage-ts.sh — model ve profil yöneticisi"
    echo "Varsayılan profil: $(get_profile)"
    echo "[1] Profilleri/modeli kur veya güncelle"
    echo "[2] Varsayılan profil ve FFmpeg ayarlarını değiştir"
    echo "[3] Profil/model önbelleklerini kaldır"
    echo "[q] Çıkış"
    read -r -p "Seçim: " action
    case "$action" in
      1)
        selected_profiles="$(select_profiles)"
        if [[ -z "$selected_profiles" ]]; then
          echo "Profil ayarları kaydedildi; model kurulumu atlandı."
          continue
        fi
        install_dependencies
        while IFS= read -r profile; do
          [[ -n "$profile" ]] && install_profile_model "$profile"
        done <<< "$selected_profiles"
        if grep -Eq '^(low|mid)$' <<< "$selected_profiles"; then install_opus; fi
        ;;
      2) configure_defaults ;;
      3) remove_profile ;;
      q|Q) return 0 ;;
      *) echo "Geçerli bir menü seçeneği girin." ;;
    esac
  done
}

install_profile_model() {
  local profile="$1" whisper_model
  case "$profile" in low) whisper_model=base;; mid) whisper_model=medium;; high|datacenter) whisper_model=large-v3;; esac
  echo "Profil $profile için Whisper $whisper_model hazırlanıyor…"
  if [[ "$profile" == "high" ]]; then
    install_high_translator
    install_high_whisper_gpu
    return
  elif [[ "$profile" == "datacenter" ]]; then
    install_datacenter_translator
    install_high_whisper_gpu
    return
  fi
  if "$is_termux"; then
    python - "$whisper_model" <<'PY'
import sys, types
sys.modules.setdefault("av", types.ModuleType("av"))
import ctranslate2
from faster_whisper import WhisperModel
compute = "int8" if "int8" in ctranslate2.get_supported_compute_types("cpu") else "float32"
WhisperModel(sys.argv[1], device="cpu", compute_type=compute)
print(f"Whisper {sys.argv[1]} hazır ({compute}).")
PY
  else
    python3 - "$whisper_model" <<'PY'
import sys
import ctranslate2
from faster_whisper import WhisperModel
compute = "int8" if "int8" in ctranslate2.get_supported_compute_types("cpu") else "float32"
WhisperModel(sys.argv[1], device="cpu", compute_type=compute)
print(f"Whisper {sys.argv[1]} hazır ({compute}).")
PY
  fi
}

if [[ "${1:-}" == "--remove" || "${1:-}" == "-r" ]]; then
  remove_profile
  exit
fi

if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
  cat <<EOF
Kullanım: $0 [--menu | --install-profile low|mid|high|datacenter | --remove]

Parametresiz çalıştırma veya --menu etkileşimli menüyü açar.
Menüden profilleri kurabilir, varsayılan profil/FFmpeg ayarlarını değiştirebilir,
önbellekleri kaldırabilirsiniz. high profili Ollama TranslateGemma 12B Q4_K_M,
datacenter profili Hugging Face TranslateGemma 27B BF16 ile whisper.cpp
large-v3 Q5_0 kurar. Datacenter için CUDA/ROCm uyumlu PyTorch gerekir.
Her iki profil de Whisper GPU backend'ini CUDA, ROCm/HIP veya Vulkan seçer.
Backend otomatik seçilir (CUDA > ROCm > Vulkan); TR_SUBTITLE_GPU_BACKEND ile
cuda, rocm ya da vulkan seçimini zorlayabilirsiniz.
EOF
  exit 0
fi

if [[ "${1:-}" == "--menu" || -z "${1:-}" ]]; then
  interactive_menu
  exit
fi

if [[ "${1:-}" == "--install-profile" ]]; then
  profile="${2:-}"
  case "$profile" in low|mid|high|datacenter) ;; *) echo "Kullanım: $0 --install-profile low|mid|high|datacenter" >&2; exit 2 ;; esac
  if [[ "$profile" == "low" || "$profile" == "mid" ]] && [[ ! -s "$model_file" ]]; then
    echo "OPUS modeli gerekli ama bulunamadı; interaktif kurulumu çalıştırın." >&2
    exit 1
  fi
  install_dependencies
  install_profile_model "$profile"
  exit 0
fi

selected_profiles="$(select_profiles)"
if [[ -z "$selected_profiles" ]]; then
  echo "Varsayılan profil kaydedildi. Model indirmesi atlandı."
  exit 0
fi
if [[ -t 0 ]]; then
  read -r -p "Seçilen profillerin eksik modelleri/bağımlılıkları kurulsun mu? [E/h] " answer
  [[ "$answer" =~ ^[Hh]$ ]] && exit 0
fi
install_dependencies
while IFS= read -r profile; do
  [[ -n "$profile" ]] || continue
  install_profile_model "$profile"
done <<< "$selected_profiles"
install_opus
echo "Kurulum tamamlandı. Varsayılan profil: $(get_profile)."
echo "  ${script_dir}/tr-subtitle -i video.mkv --copy"
