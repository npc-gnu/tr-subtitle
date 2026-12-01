# Decisions

- Use Helsinki-NLP OPUS-MT English-to-Turkish Marian in Q8_0 GGUF through CrispASR. A local M2M100 1.2B int8 ONNX sample comparison produced malformed/repetitive Turkish, so OPUS remains active.
- Translate one subtitle cue per model request. The local long-input benchmark showed drift/truncation when cues were combined; keep its results under `benchmarks/opus-local/`.
- Default to the `mid` profile and Whisper `medium`. `low` uses `base` and OPUS-MT; `mid` uses `medium` and OPUS-MT; `high` uses Whisper `large-v3` Q5_0 via whisper.cpp Vulkan and TranslateGemma 12B Q4_K_M via Ollama Vulkan.
- Run the high translation model through Ollama Vulkan so supported AMD GPUs can offload model layers. Verify nonzero GPU memory use after each generation and stop if Ollama fell back to CPU. Use Ollama’s `translategemma:12b-it-q4_K_M` quantization to fit limited VRAM and use system RAM for remaining layers. Use whisper.cpp `large-v3-q5_0` for Vulkan transcription, and unload Ollama before loading Whisper to avoid competing for VRAM.
- Do not assume CUDA or ROCm support on legacy AMD GPUs; use Ollama Vulkan where available.
- Save translation progress every three cues by default. Preserve cue order/timestamps and replace destination media only after FFmpeg succeeds.
- Keep generated media, model weights, caches, and temporary benchmark artifacts outside Git.
