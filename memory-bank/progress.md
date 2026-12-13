# Progress

## Completed

- Replaced the legacy setup script with `manage-ts.sh`, which supports profile installation/removal and persistent profile/FFmpeg settings.
- Added low/mid/high profiles; `mid`/`medium` is default. High selects TranslateGemma 12B Q4_K_M through Ollama Vulkan and Whisper `large-v3` Q5_0 through whisper.cpp Vulkan; low/mid continue using OPUS-MT.
- The gated TranslateGemma 12B safetensors are not needed by the active high profile, which uses only Ollama's Q4_K_M model. The previous faster-whisper large-v3 cache is incomplete and unused; the RX 550 exposes Vulkan through Mesa RADV.
- User installed Arch `ollama-vulkan`, added the `ollama` service account to `render`, and restarted the service. Ollama detected RX 550 Vulkan (4.0 GiB total, 2.7 GiB available). Downloaded `translategemma:12b-it-q4_K_M`; a real Turkish generation succeeded and Ollama reported 2,014,587,125 bytes of GPU VRAM for a 3,326,796,102-byte loaded model (about 61% GPU / 39% CPU). The app translation function also returned a translation and saved its checkpoint. Built whisper.cpp with Vulkan and downloaded the official `large-v3-q5_0` model; SHA1 verified. A 60-second transcription completed successfully, with RX 550 VRAM rising from ~1.5 GiB to ~3.6 GiB while Whisper ran. `manage-ts.sh --install-profile high` reran successfully. The application now checks whisper.cpp's startup log for `using Vulkan backend` and refuses silent CPU fallback. Earlier HF Whisper cache was only a partial download and is not used for high.
- Added interactive and scriptable MKV subtitle management.
- Fixed `--mkv -i <file>` to open the supplied file directly. Interactive rename now accepts several subtitle stream numbers in one operation. Scriptable MKV actions use repeated/multiple `-i` file or directory inputs instead of `--mkv-file`; `remove` supports `--mkv-subtitle all` (and the shorthand trailing `all`) to remove every subtitle stream recursively from supported media files.
- Compared low/base and mid/medium on the same short Murder Drones sample. Both completed transcription, translation, and muxing. Used MKV actions to replace the low Turkish subtitle with the mid output.
- Tested high-profile snapshot download without loading or running Whisper, then removed that temporary active cache. A 60-second sample was later transcribed end-to-end by whisper.cpp Vulkan; RX 550 VRAM rose from about 1.5 GiB to 3.6 GiB. TranslateGemma Q4 generation succeeded with Ollama reporting 2,014,587,125 bytes of VRAM use.
- `manage-ts.sh --install-profile high` reran successfully after the Vulkan integration. Hugging Face TranslateGemma cache contains only a small ref marker, not a model copy; the active model is the Ollama Q4_K_M. No redundant TranslateGemma weights were present to remove.
- Follow-up disk audit found the original gated TranslateGemma checkout under `~/.local/share/tr-subtitle/translategemma-12b-it`: about 23 GB of safetensors plus about 23 GB in `.git/lfs/objects`. This checkout is not used by high; Ollama Q4_K_M is the active model. An attempted cleanup command was rejected by automatic review, so the large directory remains pending removal and disk-space verification.
- Cleaned temporary media/model-evaluation files. High model assets and generated builds are kept outside the repository. OPUS GGUF and Whisper medium setup remain separate. An incomplete ~268 MB faster-whisper large-v3 download remains unused; the active Whisper large-v3 Q5_0 weights are stored for whisper.cpp.
- Updated desktop setup documentation and added Linux x86_64 support paths. CrispASR is installed to `~/.local/bin` on desktop Linux and located there by the app.

## Validation and next step

- Added a single-line progress display. It shows total and current-stage ETA during transcription, then only translation ETA during translation. ETA uses Whisper decode token count/time or Ollama `eval_count`/`eval_duration`; `-tps`/`--tokens-per-second` optionally exposes measured token/s. High-profile transcription processes 10-minute audio chunks.
- Verified end-to-end on the short `test-video` sample: Whisper extracted 15 cues, TranslateGemma translated all 15, and FFmpeg muxed English and Turkish subtitle tracks. `ffprobe` confirmed the `eng` and `tur` tracks. Python compilation, CLI help, progress display visibility, and `git diff --check` passed.

- Termux manual checks covered profile manager flows and earlier MKV list/extract/add/remove/rename operations. The newest multi-stream rename and recursive remove-all changes have syntax/help checks but still need a media sample run.
- Python compilation, CLI help, and `git diff --check` passed after the latest changes.
- High-profile inference was manually verified on Arch Linux x86_64 with RX 550. Other desktop distributions and end-to-end processing of a full user video have not been verified here.
- Git remote `origin` points to `git@github.com:npc-gnu/tr-subtitle.git`; this checkout is on `main` tracking `origin/main`.

- Added CUDA, ROCm/HIP, and Vulkan high-profile whisper.cpp builds. `manage-ts.sh` auto-selects CUDA > ROCm/HIP > Vulkan from installed toolchains, allows `TR_SUBTITLE_GPU_BACKEND` override, saves the selected backend, and the runtime refuses silent CPU fallback unless the chosen GPU backend is logged. Ollama checks/messages are backend-neutral. README updated. CUDA/ROCm require matching hardware for runtime validation; existing RX 550/Vulkan setup is the locally verified path.
