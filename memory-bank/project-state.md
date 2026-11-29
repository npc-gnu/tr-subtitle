# Project State

## Purpose

`tr-subtitle` transcribes media with faster-whisper, translates English cues to Turkish with profile-selected OPUS-MT or TranslateGemma, and muxes subtitle tracks into Matroska with FFmpeg.

## Supported platforms

- Linux x86_64 desktop (Ubuntu/Debian documented)
- Linux ARM64
- Termux / Android ARM64
- Windows is not currently supported by the Bash setup manager.

Desktop x86_64 paths are implemented, including CPU compute-type detection and CrispASR installation under `~/.local/bin`. A full desktop media run is still pending; the user plans to perform that test on their PC.

## Runtime and setup

- `manage-ts.sh` is the setup/model manager. With no arguments it opens the interactive menu; it can install selected profiles and remove model caches.
- Profiles: `low` = Whisper `base` + OPUS-MT; `mid` = `medium` + OPUS-MT and is default; `high` = `large-v3` + local TranslateGemma 12B.
- Manager installation downloads TranslateGemma through HF Hub with Git LFS fallback; `--profiles high` runs both models locally.
- OPUS GGUF default: `~/.local/share/tr-subtitle/opus-mt-tc-big-en-tr-q8_0.gguf`.
- User configuration: `~/.config/tr-subtitle/config.json`.
- Termux replaces PyAV decoding with FFmpeg; desktop Linux uses faster-whisper's normal audio decoder.
- Whisper chooses int8 if supported by CTranslate2 on the current CPU, otherwise float32.
- HF token is read from ignored repository-local `hightranslater.env` (`HF_TOKEN=` or `HUGGINGFACE_HUB_TOKEN=`) without printing it.
- High installs CPU-only PyTorch. ROCm support for older AMD GPUs such as RX 550 is not assumed; 12B inference needs substantial system memory.
- Translation checkpoints are written beside each output every 3 cues by default.
- Models, caches, virtual environments, build output, and media are not committed.

## CLI capabilities

- Batch video/audio inputs and directories, worker count, exclusions, external/embedded English subtitles, and per-run FFmpeg options.
- Default interactive MKV subtitle manager and scriptable `--mkv-action` operations. Scriptable actions take one or more files/directories through `-i`; directory inputs recurse over supported media extensions. `--mkv-action remove -i . --mkv-subtitle all` removes every subtitle stream from each matching file (a trailing `all` after `-i` is also accepted). Interactive rename accepts multiple global stream numbers such as `3 4` and asks for metadata for each.
- Low/mid/high profile selection with `-p`/`--profiles`.
