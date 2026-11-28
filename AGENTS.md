# Repository Guidelines

## Project Structure

`tr-subtitle` is the command-line application. `manage-ts.sh` manages profile model downloads/removal, persistent defaults, and setup; `requirements.txt` lists the Python dependency, and `README.md` contains Turkish installation and usage instructions. Keep generated models, virtual environments, and media outputs outside version control.

## Setup and Running

Use Python 3.10 or newer, FFmpeg/ffprobe, CMake, a C/C++ compiler, Git, CrispASR, and faster-whisper. Supported targets are Linux x86_64, Linux ARM64, and Termux/Android ARM64. Create and activate a Python virtual environment on desktop Linux, then run `./manage-ts.sh` to open its profile setup menu. `low`, `mid`, and `high` select Whisper `base`, `medium`, and `large-v3`; all profiles currently use the OPUS translator. The manager's high-profile setup only downloads large-v3; choosing high in the app runs it. Example invocation: `./tr-subtitle -i input.mp4 --copy --profiles mid`. Processing is local after the model files are present.

## Implementation Conventions

Keep the CLI dependency-light and compatible with Linux x86_64/ARM64 and Termux ARM64. Use Python standard-library facilities where practical, descriptive `snake_case` names, and type hints for core functions. Preserve subtitle cue order and timestamps. Translation requests run one cue at a time. Write final media to a temporary MKV in the destination directory and replace the destination only after FFmpeg succeeds.

## Validation

There is no test suite yet. For code changes, inspect CLI help and exercise the affected behavior with a short local media sample when available. Do not commit downloaded model files or test media. Document new options and setup changes in the README.

## Commits and Pull Requests

Use concise imperative commit subjects, such as `Add language selection option`. Pull requests should describe user-visible changes, list manual validation steps and results, and mention any model, FFmpeg, or platform limitations. Include sample command output when it helps explain CLI behavior.
