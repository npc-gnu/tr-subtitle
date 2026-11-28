# Decisions

- Use Helsinki-NLP OPUS-MT English-to-Turkish Marian in Q8_0 GGUF through CrispASR. A local M2M100 1.2B int8 ONNX sample comparison produced malformed/repetitive Turkish, so OPUS remains active.
- Translate one subtitle cue per model request. The local long-input benchmark showed drift/truncation when cues were combined; keep its results under `benchmarks/opus-local/`.
- Default to the `mid` profile and Whisper `medium`. `low` uses `base`; `high` uses `large-v3`. All currently use OPUS-MT.
- The manager downloads high-profile Whisper weights without loading/inference. The application can run that profile when explicitly selected.
- Save translation progress every three cues by default. Preserve cue order/timestamps and replace destination media only after FFmpeg succeeds.
- Keep generated media, model weights, caches, and temporary benchmark artifacts outside Git.
