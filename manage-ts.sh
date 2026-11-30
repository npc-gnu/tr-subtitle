#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
model_dir="${HOME}/.local/share/tr-subtitle"
config_dir="${HOME}/.config/tr-subtitle"
config_file="${config_dir}/config.json"
model_file="${model_dir}/opus-mt-tc-big-en-tr-q8_0.gguf"
high_model_dir="${model_dir}/translategemma-12b-it"
high_token_file="${script_dir}/hightranslater.env"
high_repo="google/translategemma-12b-it"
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
print(profile if profile in {"low", "mid", "high"} else "mid")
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
  echo "İndirilecek profilleri seçin (low, mid, high; boş = kurulum profili):" >&2
  read -r -p "Profiller [$current]: " selected
  selected="${selected//,/ }"
  local profile
  for profile in $selected; do
    case "$profile" in low|mid|high) ;; *) echo "Bilinmeyen profil: $profile" >&2; return 1 ;; esac
  done
  if [[ -z "$selected" && ! -s "$model_file" ]]; then selected="$current"; fi
  read -r -p "Varsayılan profil [$current]: " current
  current="${current:-$(get_profile)}"
  case "$current" in low|mid|high) save_profile "$current" ;; *) echo "Geçersiz varsayılan profil." >&2; return 1 ;; esac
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
  read -r -p "Varsayılan profil [low/mid/high] ($current): " selected_default
  selected_default="${selected_default:-$current}"
  case "$selected_default" in low|mid|high) save_profile "$selected_default";; *) echo "Geçersiz profil." >&2; return 1;; esac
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

load_high_token() {
  local token="${HF_TOKEN:-${HUGGINGFACE_HUB_TOKEN:-}}"
  if [[ -z "$token" && -f "$high_token_file" ]]; then
    token="$(python3 - "$high_token_file" <<'PY'
import pathlib, sys
for line in pathlib.Path(sys.argv[1]).read_text().splitlines():
    line = line.strip()
    if not line or line.startswith("#"):
        continue
    if line.startswith("export "):
        line = line[7:].strip()
    if "=" in line:
        name, value = line.split("=", 1)
        name = name.strip().upper()
        value = value.strip().strip("\"'")
        if value and ("TOKEN" in name or "API_KEY" in name or not name):
            print(value)
            break
    elif line:
        print(line.strip("\"'"))
        break
PY
)"
  fi
  printf '%s' "$token"
}

install_high_runtime() {
  local python_cmd
  if "$is_termux"; then python_cmd=python; else python_cmd=python3; fi
  "$python_cmd" -m pip install --index-url https://download.pytorch.org/whl/cpu 'torch>=2.6' \
    || { echo "CPU PyTorch kurulamadı. Python sürümünü ve sanal ortamı kontrol edin." >&2; return 1; }
  "$python_cmd" -m pip install 'transformers>=4.57,<5' 'accelerate>=1.2,<2' \
    || { echo "TranslateGemma Python bağımlılıkları kurulamadı." >&2; return 1; }
  "$python_cmd" -c 'import torch, transformers, accelerate; assert torch.__version__.split("+")[0] >= "2.6"' \
    || { echo "TranslateGemma çalışma ortamı doğrulanamadı." >&2; return 1; }
}

validate_high_model() {
  local path="$1" python_cmd
  if "$is_termux"; then python_cmd=python; else python_cmd=python3; fi
  [[ -s "$path/config.json" && -s "$path/model.safetensors.index.json" ]] || return 1
  "$python_cmd" - "$path" <<'PY'
import json, pathlib, sys
root = pathlib.Path(sys.argv[1])
index = json.loads((root / "model.safetensors.index.json").read_text())
shards = set(index.get("weight_map", {}).values())
if not shards:
    raise SystemExit("Model shard listesi boş")
for shard in shards:
    path = root / shard
    if not path.is_file() or path.stat().st_size < 1024 * 1024:
        raise SystemExit(f"Model parçası eksik veya LFS pointer: {shard}")
PY
}

install_high_translator() {
  local token temp_dir python_cmd
  if "$is_termux"; then python_cmd=python; else python_cmd=python3; fi
  if validate_high_model "$high_model_dir"; then
    echo "TranslateGemma high modeli zaten indirilmiş ve doğrulandı."
    install_high_runtime
    return 0
  elif [[ -e "$high_model_dir" ]]; then
    echo "Mevcut TranslateGemma dizini eksik; yeniden indirilecek." >&2
    rm -rf "$high_model_dir"
  fi
  token="$(load_high_token)"
  if "$is_termux"; then
    echo "TranslateGemma high kurulumu Termux'ta desteklenmiyor; PyTorch/12B çalışma ortamı için Linux masaüstü kullanın." >&2
    return 1
  fi
  temp_dir="$(mktemp -d "${high_model_dir}.download.XXXXXX")"
  echo "TranslateGemma 12B high modeli indiriliyor (büyük indirme; disk alanı ve bellek gerekir)…"
  local hf_pid hf_status previous_size current_size idle_seconds
  if [[ -n "$token" ]]; then
    HF_TOKEN="$token" "$python_cmd" - "$high_repo" "$temp_dir" >"${temp_dir}/.hf-download.log" 2>&1 <<'PY' &
import os, sys
from huggingface_hub import snapshot_download
snapshot_download(repo_id=sys.argv[1], local_dir=sys.argv[2], token=os.environ["HF_TOKEN"])
PY
    hf_pid=$!
    previous_size=-1
    idle_seconds=0
    while kill -0 "$hf_pid" 2>/dev/null; do
      sleep 15
      current_size="$(du -sb "$temp_dir" 2>/dev/null | awk '{print $1}')"
      current_size="${current_size:-0}"
      if [[ "$current_size" != "$previous_size" ]]; then
        previous_size="$current_size"
        idle_seconds=0
      else
        idle_seconds=$((idle_seconds + 15))
      fi
      if (( idle_seconds >= 180 )); then
        echo "HF aktarımı 3 dakika ilerlemedi; Git LFS yedeğine geçiliyor…" >&2
        kill "$hf_pid" 2>/dev/null || true
        break
      fi
    done
    if wait "$hf_pid"; then hf_status=0; else hf_status=$?; fi
    if (( hf_status != 0 )); then
      echo "HF indirme hatası; ayrıntılar güvenlik için gösterilmeyen geçici günlükteydi." >&2
    fi
  else
    hf_status=1
  fi
  rm -f "${temp_dir}/.hf-download.log"
  if [[ "$hf_status" == 0 ]]; then
    if validate_high_model "$temp_dir"; then
      mv "$temp_dir" "$high_model_dir"
      echo "TranslateGemma HF istemcisiyle indirildi ve doğrulandı."
      install_high_runtime
      return 0
    fi
    echo "HF istemcisi tamamlandı ancak model dosyaları doğrulanamadı; Git LFS deneniyor." >&2
  fi
  echo "HF istemcisiyle indirme başarısız; Git LFS yöntemine geçiliyor…" >&2
  rm -rf "$temp_dir"
  temp_dir="$(mktemp -d "${high_model_dir}.download.XXXXXX")"
  if ! git lfs version >/dev/null 2>&1; then
    if "$is_termux"; then
      pkg install -y git-lfs || { echo "Git LFS kurulamadı; fallback indirme yapılamıyor." >&2; return 1; }
    elif [[ -f /etc/arch-release ]]; then
      echo "Git LFS kurulu değil. Arch Linux'ta önce 'sudo pacman -S git-lfs' çalıştırıp high kurulumunu yeniden deneyin." >&2
      rm -rf "$temp_dir"
      return 1
    elif command -v apt-get >/dev/null 2>&1; then
      sudo apt-get install -y git-lfs || { echo "Git LFS kurulamadı; fallback indirme yapılamıyor." >&2; rm -rf "$temp_dir"; return 1; }
    fi
  fi
  git lfs version >/dev/null 2>&1 || { echo "Git LFS kurulu değil; fallback indirme yapılamıyor." >&2; rm -rf "$temp_dir"; return 1; }
  if [[ -n "$token" ]]; then
    local askpass="${temp_dir}/.askpass"
    cat > "$askpass" <<'SH'
#!/bin/sh
case "$1" in *Username*) printf '%s\n' 'hf-user' ;; *) printf '%s\n' "$HF_TOKEN" ;; esac
SH
    chmod 700 "$askpass"
    if ! HF_TOKEN="$token" GIT_ASKPASS="$askpass" GIT_TERMINAL_PROMPT=0 GIT_LFS_SKIP_SMUDGE=1 \
      git clone "https://huggingface.co/${high_repo}" "$temp_dir/repo"; then
      rm -rf "$temp_dir"
      return 1
    fi
    git -C "$temp_dir/repo" lfs install --local
    if ! HF_TOKEN="$token" GIT_ASKPASS="$askpass" GIT_TERMINAL_PROMPT=0 git -C "$temp_dir/repo" lfs pull; then
      rm -rf "$temp_dir"
      return 1
    fi
    rm -f "$askpass"
  else
    GIT_LFS_SKIP_SMUDGE=1 git clone "git@hf.co:${high_repo}" "$temp_dir/repo" || { rm -rf "$temp_dir"; return 1; }
    git -C "$temp_dir/repo" lfs install --local
    git -C "$temp_dir/repo" lfs pull || { rm -rf "$temp_dir"; return 1; }
  fi
  validate_high_model "${temp_dir}/repo" || { rm -rf "$temp_dir"; echo "Git LFS tamamlandı ancak model dosyaları eksik veya LFS pointer olarak kaldı." >&2; return 1; }
  mv "${temp_dir}/repo" "$high_model_dir"
  rm -rf "$temp_dir"
  echo "TranslateGemma Git LFS ile indirildi."
  install_high_runtime
}

remove_profile() {
  local selected profile model
  read -r -p "Kaldırılacak profil(ler) [low/mid/high]: " selected
  selected="${selected//,/ }"
  for profile in $selected; do
    case "$profile" in
      low|mid|high)
        echo "$profile profili kullanılıyor: Whisper $(case "$profile" in low) echo base;; mid) echo medium;; high) echo large-v3;; esac), çeviri OPUS-MT."
        ;;
      *) echo "Bilinmeyen profil: $profile" >&2; return 1 ;;
    esac
  done
  read -r -p "Paylaşılan OPUS modelini kaldır? [e/H] " answer
  if [[ "$answer" =~ ^[Ee]$ ]]; then rm -f "$model_file"; fi
  read -r -p "Seçili profillerin Whisper önbelleğini de kaldır? [e/H] " answer
  if [[ "$answer" =~ ^[Ee]$ ]]; then
    for profile in $selected; do
      case "$profile" in low) model=base;; mid) model=medium;; high) model=large-v3;; esac
      rm -rf "${HOME}/.cache/huggingface/hub/models--Systran--faster-whisper-${model}"
    done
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
        install_opus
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
  case "$profile" in low) whisper_model=base;; mid) whisper_model=medium;; high) whisper_model=large-v3;; esac
  echo "Profil $profile için Whisper $whisper_model hazırlanıyor…"
  if [[ "$profile" == "high" ]]; then
    install_high_translator
    if "$is_termux"; then
      python - "$whisper_model" <<'PY'
import sys
from huggingface_hub import snapshot_download
path = snapshot_download(repo_id=f"Systran/faster-whisper-{sys.argv[1]}")
from faster_whisper import WhisperModel
import ctranslate2
compute = "int8" if "int8" in ctranslate2.get_supported_compute_types("cpu") else "float32"
WhisperModel(path, device="cpu", compute_type=compute)
print(f"Whisper {sys.argv[1]} indirildi ve doğrulandı; çıkarım çalıştırılmadı.")
PY
    else
      python3 - "$whisper_model" <<'PY'
import sys
from huggingface_hub import snapshot_download
path = snapshot_download(repo_id=f"Systran/faster-whisper-{sys.argv[1]}")
from faster_whisper import WhisperModel
import ctranslate2
compute = "int8" if "int8" in ctranslate2.get_supported_compute_types("cpu") else "float32"
WhisperModel(path, device="cpu", compute_type=compute)
print(f"Whisper {sys.argv[1]} indirildi ve doğrulandı; çıkarım çalıştırılmadı.")
PY
    fi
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
Kullanım: $0 [--menu | --install-profile low|mid|high | --remove]

Parametresiz çalıştırma veya --menu etkileşimli menüyü açar.
Menüden profilleri kurabilir, varsayılan profil/FFmpeg ayarlarını değiştirebilir,
önbellekleri kaldırabilirsiniz. high profili TranslateGemma ve Whisper large-v3
dosyalarını indirip doğrular; ses çıkarımı/çevirisi çalıştırmaz.
EOF
  exit 0
fi

if [[ "${1:-}" == "--menu" || -z "${1:-}" ]]; then
  interactive_menu
  exit
fi

if [[ "${1:-}" == "--install-profile" ]]; then
  profile="${2:-}"
  case "$profile" in low|mid|high) ;; *) echo "Kullanım: $0 --install-profile low|mid|high" >&2; exit 2 ;; esac
  if [[ "$profile" != "high" && ! -s "$model_file" ]]; then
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
  case "$profile" in
    low) whisper_model=base ;;
    mid) whisper_model=medium ;;
    high) whisper_model=large-v3 ;;
  esac
  echo "Profil $profile için Whisper $whisper_model hazırlanıyor…"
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
from faster_whisper import WhisperModel
WhisperModel(sys.argv[1], device="cpu", compute_type="int8")
print(f"Whisper {sys.argv[1]} hazır.")
PY
  fi
done <<< "$selected_profiles"
install_opus
echo "Kurulum tamamlandı. Varsayılan profil: $(get_profile)."
echo "  ${script_dir}/tr-subtitle -i video.mkv --copy"
