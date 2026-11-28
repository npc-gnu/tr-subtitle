# Progress

## Completed

- Replaced the legacy setup script with `manage-ts.sh`, which supports profile installation/removal and persistent profile/FFmpeg settings.
- Added low/mid/high Whisper profiles; `mid`/`medium` is the default. All profiles currently use the selected OPUS-MT translator.
- Added interactive and scriptable MKV subtitle management.
- Compared low/base and mid/medium on the same short Murder Drones sample. Both completed transcription, translation, and muxing. Used MKV actions to replace the low Turkish subtitle with the mid output.
- Tested high-profile snapshot download without loading or running Whisper, then removed that temporary active cache.
- Cleaned temporary media/model-evaluation files. Current active model files are Whisper medium and OPUS GGUF. A separate model backup was retained outside the repository.
- Updated desktop setup documentation and added Linux x86_64 support paths. CrispASR is installed to `~/.local/bin` on desktop Linux and located there by the app.

## Validation and next step

- Termux manual checks covered profile manager flows and MKV list/extract/add/remove/rename operations.
- Python compilation, Bash syntax, CLI help, and `git diff --check` passed after the latest changes.
- Full desktop x86_64 media/model testing is pending; the user will test after moving to their PC.
- No Git remote is configured in this checkout. Set the intended remote before pushing.
