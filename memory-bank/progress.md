# Progress

## Completed

- Replaced the legacy setup script with `manage-ts.sh`, which supports profile installation/removal and persistent profile/FFmpeg settings.
- Added low/mid/high profiles; `mid`/`medium` is default. High selects TranslateGemma 12B Q4_K_M through Ollama Vulkan and Whisper `large-v3` Q5_0 through whisper.cpp Vulkan; low/mid continue using OPUS-MT.
- The original gated TranslateGemma 12B safetensors were downloaded and checked out through Git LFS; these weights remain outside the repository. The previous faster-whisper large-v3 cache is incomplete; the RX 550 exposes Vulkan through Mesa RADV.
- User installed Arch `ollama-vulkan`, added the `ollama` service account to `render`, and restarted the service. Ollama detected RX 550 Vulkan (4.0 GiB total, 2.7 GiB available). Downloaded `translategemma:12b-it-q4_K_M`; a real Turkish generation succeeded and Ollama reported 2,014,587,125 bytes of GPU VRAM for a 3,326,796,102-byte loaded model (about 61% GPU / 39% CPU). The app translation function also returned a translation and saved its checkpoint. Built whisper.cpp with Vulkan and downloaded the official `large-v3-q5_0` model; SHA1 verified. A 60-second transcription completed successfully, with RX 550 VRAM rising from ~1.5 GiB to ~3.6 GiB while Whisper ran. `manage-ts.sh --install-profile high` reran successfully. The application now checks whisper.cpp's startup log for `using Vulkan backend` and refuses silent CPU fallback. Earlier HF Whisper cache was only a partial download and is not used for high.
- Added interactive and scriptable MKV subtitle management.
- Fixed `--mkv -i <file>` to open the supplied file directly. Interactive rename now accepts several subtitle stream numbers in one operation. Scriptable MKV actions use repeated/multiple `-i` file or directory inputs instead of `--mkv-file`; `remove` supports `--mkv-subtitle all` (and the shorthand trailing `all`) to remove every subtitle stream recursively from supported media files.
- Compared low/base and mid/medium on the same short Murder Drones sample. Both completed transcription, translation, and muxing. Used MKV actions to replace the low Turkish subtitle with the mid output.
- Tested high-profile snapshot download without loading or running Whisper, then removed that temporary active cache.
- Cleaned temporary media/model-evaluation files. High model assets and generated builds are kept outside the repository. The previous TranslateGemma safetensors, Ollama Q4 model, and OPUS GGUF/Whisper medium setup remain separate. A separate model backup was retained outside the repository.
- Updated desktop setup documentation and added Linux x86_64 support paths. CrispASR is installed to `~/.local/bin` on desktop Linux and located there by the app.

## Validation and next step

- Termux manual checks covered profile manager flows and earlier MKV list/extract/add/remove/rename operations. The newest multi-stream rename and recursive remove-all changes have syntax/help checks but still need a media sample run.
- Python compilation, CLI help, and `git diff --check` passed after the latest changes.
- Full desktop x86_64 media/model testing is pending; the user will test after moving to their PC.
- Git remote `origin` points to `git@github.com:npc-gnu/tr-subtitle.git`; this checkout is on `main` tracking `origin/main`.
