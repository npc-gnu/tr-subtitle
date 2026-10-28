# Repository Guidelines

## Project Structure

`tr-subtitle` is the command-line application. `setup-model.sh` downloads the default GGUF translation model, `requirements.txt` lists the Python dependency, and `README.md` contains Turkish installation and usage instructions. Keep generated models, virtual environments, and media outputs outside version control.

## Setup and Running

Use Python 3.10 or newer, FFmpeg, `llama-cli` from llama.cpp, and faster-whisper. Set up a virtual environment and install `requirements.txt`; build or install llama.cpp and put `llama-cli` on `PATH`; then run `./setup-model.sh` once to download the model. Example invocation: `./tr-subtitle input.mp4 --copy`. Processing is local after the model files are present.

## Implementation Conventions

Keep the CLI dependency-light and compatible with Ubuntu on ARM64. Use Python standard-library facilities where practical, descriptive `snake_case` names, and type hints for core functions. Preserve subtitle cue order and timestamps. Translation batches should remain small so each fresh llama.cpp process resets context. Write final media to a temporary MKV in the destination directory and replace the destination only after FFmpeg succeeds.

## Validation

There is no test suite yet. For code changes, inspect CLI help and exercise the affected behavior with a short local media sample when available. Do not commit downloaded model files or test media. Document new options and setup changes in the README.

## Commits and Pull Requests

Use concise imperative commit subjects, such as `Add language selection option`. Pull requests should describe user-visible changes, list manual validation steps and results, and mention any model, FFmpeg, or platform limitations. Include sample command output when it helps explain CLI behavior.
