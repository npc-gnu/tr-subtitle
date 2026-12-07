# Project State

## Purpose

`tr-subtitle` transcribes media with Whisper, translates English cues to Turkish with profile-selected OPUS-MT or TranslateGemma, and muxes subtitle tracks into Matroska with FFmpeg.

## Supported platforms

- Linux x86_64 desktop (Ubuntu/Debian documented)
- Linux ARM64
- Termux / Android ARM64
- Windows is not currently supported by the Bash setup manager.

Desktop x86_64 paths are implemented, including CPU compute-type detection and CrispASR installation under `~/.local/bin`. On the Arch RX 550 system, high-profile Whisper Vulkan and TranslateGemma Ollama Vulkan inference have both completed successfully.

## Runtime and setup

- `manage-ts.sh` is the setup/model manager. With no arguments it opens the interactive menu; it can install selected profiles and remove model caches.
- Profiles: `low` = Whisper `base` + OPUS-MT; `mid` = `medium` + OPUS-MT and is default; `high` = Whisper `large-v3` Q5_0 through whisper.cpp Vulkan + TranslateGemma 12B Q4_K_M through Ollama Vulkan.
- Manager installs TranslateGemma Q4_K_M through Ollama and builds whisper.cpp with Vulkan plus the large-v3 Q5_0 model; high uses both locally and unloads Ollama before Whisper takes GPU memory. Runtime checks require Vulkan to start successfully for both high-profile models, preventing silent CPU fallback.
- High uses only Ollama's `translategemma:12b-it-q4_K_M`; the gated Hugging Face TranslateGemma safetensors are not needed at runtime. The old faster-whisper large-v3 download is incomplete and unused by high.
- A separate clone at `~/.local/share/tr-subtitle/translategemma-12b-it` contains the original 5-part safetensors (about 23 GB) plus about 23 GB of duplicate Git LFS object storage. It is not used by the application; only the Ollama Q4_K_M model is needed. Cleanup was blocked by automatic command review on 2026-12-01, so its removal and reclaimed disk space are not yet verified.
- OPUS GGUF default: `~/.local/share/tr-subtitle/opus-mt-tc-big-en-tr-q8_0.gguf`.
- User configuration: `~/.config/tr-subtitle/config.json`.
- Termux replaces PyAV decoding with FFmpeg; desktop Linux uses faster-whisper's normal audio decoder.
- Whisper chooses int8 if supported by CTranslate2 on the current CPU, otherwise float32.
- High translation uses the Ollama API at localhost and verifies reported GPU VRAM after generation; it fails rather than silently accepting CPU-only translation.
- Arch high setup requires `ollama-vulkan` and the Ollama service account in the `render` group. RX 550 is handled through Vulkan rather than assumed ROCm support; its 4 GiB VRAM means Ollama must also use system RAM. High Whisper transcription uses whisper.cpp Vulkan; low/mid continue using faster-whisper/CTranslate2 CPU.
- Translation checkpoints are written beside each output every 3 cues by default.
- Models, caches, virtual environments, build output, and media are not committed.

## CLI capabilities

- Batch video/audio inputs and directories, worker count, exclusions, external/embedded English subtitles, and per-run FFmpeg options.
- Default interactive MKV subtitle manager and scriptable `--mkv-action` operations. Scriptable actions take one or more files/directories through `-i`; directory inputs recurse over supported media extensions. `--mkv-action remove -i . --mkv-subtitle all` removes every subtitle stream from each matching file (a trailing `all` after `-i` is also accepted). Interactive rename accepts multiple global stream numbers such as `3 4` and asks for metadata for each.
- Low/mid/high profile selection with `-p`/`--profiles`.
- Progress uses one terminal line. During transcription it shows total and current-stage ETA; during translation it shows only translation ETA. Whisper's decode token count/time and Ollama's `eval_count`/`eval_duration` provide measured token rates for ETA calculations. Token/s is hidden unless `-tps`/`--tokens-per-second` is set. High-profile Whisper input is processed in 10-minute audio chunks.
- Processing failures are printed with their source path. `--error-log PATH` appends timestamps, source paths, exception details, and Python tracebacks.
