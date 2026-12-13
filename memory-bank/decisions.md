# Decisions

- Use Helsinki-NLP OPUS-MT English-to-Turkish Marian in Q8_0 GGUF through CrispASR. A local M2M100 1.2B int8 ONNX sample comparison produced malformed/repetitive Turkish, so OPUS remains active.
- Translate one subtitle cue per model request. The local long-input benchmark showed drift/truncation when cues were combined; keep its results under `benchmarks/opus-local/`.
- Default to the `mid` profile and Whisper `medium`. `low` uses `base` and OPUS-MT; `mid` uses `medium` and OPUS-MT; `high` uses Whisper `large-v3` Q5_0 via whisper.cpp CUDA, ROCm/HIP, or Vulkan and TranslateGemma 12B Q4_K_M via Ollama GPU acceleration.
- Run the high translation model through the installed Ollama GPU backend (CUDA, ROCm, or Vulkan) so the host GPU can offload model layers. Verify nonzero GPU memory use after each generation and stop if Ollama fell back to CPU. Use Ollama’s `translategemma:12b-it-q4_K_M` quantization to fit limited VRAM and use system RAM for remaining layers. Use whisper.cpp `large-v3-q5_0` for CUDA, ROCm/HIP, or Vulkan transcription, and unload Ollama before loading Whisper to avoid competing for VRAM.
- Prefer whisper.cpp backends in CUDA > ROCm/HIP > Vulkan order when their toolchains are installed; setup can force a backend with `TR_SUBTITLE_GPU_BACKEND`. Require logs to confirm actual GPU initialization. Do not infer that an AMD GPU supports ROCm; Vulkan remains the cross-vendor option.
- Save translation progress every three cues by default. Preserve cue order/timestamps and replace destination media only after FFmpeg succeeds.
- Keep generated media, model weights, caches, and temporary benchmark artifacts outside Git.
