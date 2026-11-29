# Progress

## Completed

- Replaced the legacy setup script with `manage-ts.sh`, which supports profile installation/removal and persistent profile/FFmpeg settings.
- Added low/mid/high profiles; `mid`/`medium` is default. High selects local TranslateGemma 12B with HF Hub/Git LFS download fallback; low/mid continue using OPUS-MT.
- Verified `hightranslater.env` is ignored and untracked without displaying its contents. High setup recognizes common dotenv key formats; TranslateGemma download started successfully on Arch and was still progressing at last check. Model inference has not been tested.
- Added interactive and scriptable MKV subtitle management.
- Fixed `--mkv -i <file>` to open the supplied file directly. Interactive rename now accepts several subtitle stream numbers in one operation. Scriptable MKV actions use repeated/multiple `-i` file or directory inputs instead of `--mkv-file`; `remove` supports `--mkv-subtitle all` (and the shorthand trailing `all`) to remove every subtitle stream recursively from supported media files.
- Compared low/base and mid/medium on the same short Murder Drones sample. Both completed transcription, translation, and muxing. Used MKV actions to replace the low Turkish subtitle with the mid output.
- Tested high-profile snapshot download without loading or running Whisper, then removed that temporary active cache.
- Cleaned temporary media/model-evaluation files. Current active model files are Whisper medium and OPUS GGUF. A separate model backup was retained outside the repository.
- Updated desktop setup documentation and added Linux x86_64 support paths. CrispASR is installed to `~/.local/bin` on desktop Linux and located there by the app.

## Validation and next step

- Termux manual checks covered profile manager flows and earlier MKV list/extract/add/remove/rename operations. The newest multi-stream rename and recursive remove-all changes have syntax/help checks but still need a media sample run.
- Python compilation, CLI help, and `git diff --check` passed after the latest changes.
- Full desktop x86_64 media/model testing is pending; the user will test after moving to their PC.
- Git remote `origin` points to `git@github.com:npc-gnu/tr-subtitle.git`; this checkout is on `main` tracking `origin/main`.
