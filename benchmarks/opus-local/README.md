# OPUS Multi-line Input Benchmark

## Method

Ran the local `crispasr` executable with the installed `opus-mt-tc-big-en-tr-q8_0.gguf` model, English-to-Turkish mode, and `--translate-max-tokens 4096`. Each run translated the same prefix of `literary-100.en.txt` as one input string. Raw stdout and stderr are saved beside the source. The 100-line source is 665 words and 882 Marian encoder positions.

## Results

| Input lines | Encoder positions | Output | Assessment |
|---:|---:|---|---|
| 5 | 47 | 5 translated sentences | Coherent; a few literal choices |
| 10 | 92 | 10 sentences | All emitted; final pronoun became ambiguous |
| 12 | 108 | 11 sentences | Last sentence changed meaning |
| 15 | 132 | About 11 sentences | Remaining source omitted |
| 25 | 216 | About 10 sentences | Remaining source omitted |
| 50 | 444 | About 9 sentences | Remaining source omitted; several errors |
| 100 | 882 | About 11 sentences | Repetition and nonsense; most source omitted |

A separate verbose 100-line draft contained 1,349 SentencePiece tokens. CrispASR rejected it with “the model has 1024 positions — split the text.”

## Conclusion

The failure point is well below 50 lines. Five lines is a conservative upper bound for a combined request on this sample; ten lines is already less reliable. The application currently invokes translation once per cue, so it avoids these long-input failures. OPUS is not a conversational model and does not maintain cross-request context. No batching change was made based on this test.
