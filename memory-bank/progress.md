# Progress

## Completed

- Switched the app from the Dolphin/Qwen instruction model workflow to OPUS-MT English-to-Turkish Marian GGUF.
- Updated `tr-subtitle`, `setup-model.sh`, and `README.md` for the OPUS runtime.
- Removed the installed Dolphin and Qwen translation GGUF files and placed the OPUS GGUF at the default path.
- Installed the existing local CrispASR build as `crispasr` in Termux PATH.
- Verified Python compilation, setup script syntax, and CLI help.
- Initialized Git and committed the step-1 changes.

## Active task

Run the user-approved step-2 local translation benchmark, increasing literary input sizes from 100 lines to 200, 250, and onward until OPUS shows quality or truncation problems. Do not alter project batching/context configuration based on this benchmark until the user approves the results.

## Benchmark notes

OPUS-MT Marian is a sequence-to-sequence translation model, not a conversational model with persistent chat context. Longer input may exceed the model's effective source length or degrade cue alignment; record output length, line preservation, truncation/repetition, and semantic drift at each size.
