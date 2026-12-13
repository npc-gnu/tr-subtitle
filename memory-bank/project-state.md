# Project State

## Purpose

`tr-subtitle` transcribes media with Whisper, translates English cues to Turkish with profile-selected OPUS-MT or TranslateGemma, and muxes subtitle tracks into Matroska with FFmpeg.

## Supported platforms

- Linux x86_64 desktop (Ubuntu/Debian documented)
- Linux ARM64
- Termux / Android ARM64
- Windows is not currently supported by the Bash setup manager.

Desktop x86_64 paths are implemented, including CPU compute-type detection and CrispASR installation under `~/.local/bin`. On the Arch RX 550 system, high-profile Whisper Vulkan and TranslateGemma Ollama GPU inference have completed successfully. CUDA/ROCm pathways are implemented but require verification on matching hardware.

## Runtime and setup

- `manage-ts.sh` is the setup/model manager. With no arguments it opens the interactive menu; it can install selected profiles and remove model caches.
- Profiles: `low` = Whisper `base` + OPUS-MT; `mid` = `medium` + OPUS-MT and is default; `high` = Whisper `large-v3` Q5_0 through whisper.cpp CUDA, ROCm/HIP, or Vulkan + TranslateGemma 12B Q4_K_M through Ollama’s installed GPU backend; `datacenter` uses the same Whisper configuration plus Hugging Face TranslateGemma 27B BF16 through Transformers/Accelerate with automatic device mapping.
- Manager installs TranslateGemma Q4_K_M through Ollama for `high`, or downloads `google/translategemma-27b-it` to the local model directory for `datacenter` after compatible PyTorch and Transformers dependencies are present. Both build whisper.cpp with CUDA, ROCm/HIP, or Vulkan plus the large-v3 Q5_0 model. Automatic Whisper backend selection prefers CUDA, then ROCm/HIP, then Vulkan; `TR_SUBTITLE_GPU_BACKEND` can force one during setup. The selected backend is saved in user config; runtime checks confirm it started and refuse silent CPU fallback. High unloads Ollama before Whisper takes GPU memory.
- High uses only Ollama's `translategemma:12b-it-q4_K_M`; its previous 12B Hugging Face safetensors checkout is unused by high. Datacenter uses the gated Hugging Face 27B BF16 snapshot (requires Gemma license acceptance and Hugging Face authentication). The old faster-whisper large-v3 download is incomplete and unused by high. Ollama may use CUDA, ROCm, or Vulkan; app validates nonzero GPU VRAM rather than assuming a vendor/backend.
- A separate clone at `~/.local/share/tr-subtitle/translategemma-12b-it` contains the original 5-part safetensors (about 23 GB) plus about 23 GB of duplicate Git LFS object storage. It is not used by the application; only the Ollama Q4_K_M model is needed. Cleanup was blocked by automatic command review on 2026-12-01, so its removal and reclaimed disk space are not yet verified.
- OPUS GGUF default: `~/.local/share/tr-subtitle/opus-mt-tc-big-en-tr-q8_0.gguf`.
- User configuration: `~/.config/tr-subtitle/config.json`.
- Termux replaces PyAV decoding with FFmpeg; desktop Linux uses faster-whisper's normal audio decoder.
- Whisper chooses int8 if supported by CTranslate2 on the current CPU, otherwise float32.
- High translation uses the Ollama API at localhost and verifies reported GPU VRAM after generation; it fails rather than silently accepting CPU-only translation. Datacenter loads the local 27B model with Transformers `device_map="auto"`; compatible accelerator-enabled PyTorch, Transformers, Accelerate, and roughly 60 GB free disk are required.
- On Arch, install Ollama with the GPU backend appropriate for the system. Vulkan-based Ollama may need its service account in `render`. RX 550 is handled through Vulkan; its 4 GiB VRAM means Ollama must also use system RAM. Low/mid continue using faster-whisper/CTranslate2 CPU.
- Translation checkpoints are written beside each output every 3 cues by default.
- Models, caches, virtual environments, build output, and media are not committed.

## CLI capabilities

- Batch video/audio inputs and directories, worker count, exclusions, external/embedded English subtitles, and per-run FFmpeg options.
- Audio-only inputs are detected from FFprobe streams. They always produce separate `<name>.<source-language>.srt` and `<name>.Turkish.srt` files beside the source, regardless of `--copy` or `--output`; those options remain for video outputs. Mixed audio/video batches are supported.
- The source-language SRT is atomically written beside the input immediately after subtitle extraction and before translation; it remains available if translation fails or is interrupted. English input uses `<name>.English.srt`.
- Default interactive MKV subtitle manager and scriptable `--mkv-action` operations. Scriptable actions take one or more files/directories through `-i`; directory inputs recurse over supported media extensions. `--mkv-action remove -i . --mkv-subtitle all` removes every subtitle stream from each matching file (a trailing `all` after `-i` is also accepted). Interactive rename accepts multiple global stream numbers such as `3 4` and asks for metadata for each.
- Low/mid/high/datacenter profile selection with `-p`/`--profiles`.
- High-profile whisper.cpp GPU choice is persisted as `gpu_backend` (`cuda`, `rocm`, or `vulkan`) by `manage-ts.sh`; `--gpu-backend` can override it for one run. Setup auto-selects CUDA > ROCm/HIP > Vulkan according to installed toolchains, or can be forced with `TR_SUBTITLE_GPU_BACKEND`. The runtime checks whisper.cpp startup output for the requested backend. Ollama GPU usage is checked through its vendor-neutral VRAM report.
- Progress uses one terminal line. During transcription it shows total and current-stage ETA; during translation it shows only translation ETA. Whisper's decode token count/time and Ollama's `eval_count`/`eval_duration` provide measured token rates for ETA calculations. Token/s is hidden unless `-tps`/`--tokens-per-second` is set. High-profile Whisper input is processed in 10-minute audio chunks.
- Processing failures are printed with their source path. `--error-log PATH` appends timestamps, source paths, exception details, and Python tracebacks.
