# Decisions

- Use `Helsinki-NLP/opus-mt-tc-big-en-tr` converted to Q8_0 GGUF (`cstr/opus-mt-tc-big-en-tr-GGUF`) as the translation model.
- Keep checkpoint interval at 3 subtitle cues unless the user chooses otherwise.
- Keep long-input benchmark results separate from code changes until the user approves the tested safe interval.
- Do not treat OPUS as a chat model: each request is a translation input and does not carry conversational memory from previous requests.
- Benchmark candidate: a combined translation request should stay at 5 subtitle lines or fewer. The current app remains one cue per request because multi-cue outputs lost or distorted lines and cannot be safely aligned back to cues.
