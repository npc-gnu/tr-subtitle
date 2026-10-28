# Progress

## Completed

- Switched the app from the Dolphin/Qwen instruction model workflow to OPUS-MT English-to-Turkish Marian GGUF.
- Updated `tr-subtitle`, `setup-model.sh`, and `README.md` for the OPUS runtime.
- Removed the installed Dolphin and Qwen translation GGUF files and placed the OPUS GGUF at the default path.
- Installed the existing local CrispASR build as `crispasr` in Termux PATH.
- Verified Python compilation, setup script syntax, and CLI help.
- Initialized Git and committed the step-1 changes.

## Step 2 benchmark complete

- Ran the OPUS model locally against the same opening of a 100-line literary story at several input sizes. Full text and raw model output are in `benchmarks/opus-local/`.
- 5 lines (47 encoder positions): all 5 translated coherently.
- 10 lines (92 positions): all 10 emitted; overall meaning held, with a pronoun ambiguity in the final line.
- 12 lines (108 positions): final sentence degraded into incorrect meaning.
- 15 lines (132 positions): output stopped after about 11 cues.
- 25 lines (216 positions) and 50 lines (444 positions): output stopped after about 10 and 9 cues respectively.
- 100 short lines (882 positions): output became repetitive nonsense after the opening and did not cover the source.
- A verbose 100-line draft exceeded the model's 1,024 encoder positions (1,349 subword tokens) and CrispASR rejected it.

The conservative candidate for any future multi-cue request is at most 5 lines. The current app translates one subtitle cue per call already, so no code change was needed after the benchmark. OPUS has no persistent chat context to carry between calls. Keep the runtime per-cue unless the user explicitly requests a different output-alignment design.

No 200/250/300-line requests were sent because quality had already failed by 12 lines and the model rejected a verbose 100-line input at its position limit.

## Benchmark notes

OPUS-MT Marian is a sequence-to-sequence translation model, not a conversational model with persistent chat context. Longer input may exceed the model's effective source length or degrade cue alignment; record output length, line preservation, truncation/repetition, and semantic drift at each size.
