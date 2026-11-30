# Decisions

- Use Helsinki-NLP OPUS-MT English-to-Turkish Marian in Q8_0 GGUF through CrispASR. A local M2M100 1.2B int8 ONNX sample comparison produced malformed/repetitive Turkish, so OPUS remains active.
- Translate one subtitle cue per model request. The local long-input benchmark showed drift/truncation when cues were combined; keep its results under `benchmarks/opus-local/`.
- Default to the `mid` profile and Whisper `medium`. `low` uses `base` and OPUS-MT; `mid` uses `medium` and OPUS-MT; `high` uses `large-v3` and local TranslateGemma 12B.
- Download TranslateGemma through HF Hub first and retry through Git LFS if it fails. Initialize Git LFS locally before pulling so pointer files are checked out as model weights. Read credentials from ignored `hightranslater.env` without displaying them.
- Install CPU-only PyTorch for high profile; do not assume CUDA or unsupported legacy AMD ROCm hardware.
- Save translation progress every three cues by default. Preserve cue order/timestamps and replace destination media only after FFmpeg succeeds.
- Keep generated media, model weights, caches, and temporary benchmark artifacts outside Git.
