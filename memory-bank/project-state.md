# Project State

## Purpose

`tr-subtitle` transcribes media locally with faster-whisper, translates subtitles to Turkish, and muxes original and Turkish subtitle tracks into Matroska with FFmpeg.

## Runtime and setup

- Termux is the primary deployment environment; Ubuntu/proot is also documented.
- Termux Whisper defaults to `base`; Ubuntu defaults to `small`.
- OPUS-MT Marian GGUF is the selected English-to-Turkish translator.
- Termux uses CrispASR's `crispasr` executable for Marian GGUF translation.
- Default translation model path: `~/.local/share/tr-subtitle/opus-mt-tc-big-en-tr-q8_0.gguf`.
- `setup-model.sh` installs dependencies/model and builds CrispASR on Termux.
- Subtitle translation checkpoints every 3 cues by default (`-s/--save` changes the interval), and resumes from the checkpoint.
- Generated models, environments, media, and build trees are not versioned.

## User constraints

- Do not update the application based on long-context benchmark outcomes until the user reviews and approves those outcomes.
- Keep benchmark prose literary and compare OPUS output at incrementally larger input sizes.
