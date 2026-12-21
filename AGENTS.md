# AGENTS.md

**Project:** `bazel_hermetic_platformio` — Bazel rules that build
PlatformIO-style firmware hermetically: a board catalogue (PlatformIO board
ids → toolchain, Arduino framework package, flash images), the platforms'
toolchains as module-scoped `bazel_cc_hermetic` cc tags, the `platformio`
module extension (framework packages, root-module patches), the
ESP32-S2/S3 and UF2 image rules, and `pio_firmware` (a PlatformIO env as one
macro). Built on https://github.com/mantasindrasius/bazel-cc-hermetic and
https://github.com/mantasindrasius/bazel-arduino-framework.

## Toolchain

| Action | Command | Notes |
|--------|---------|-------|
| Build | `bazel build //...` | Root module. `bazel` is Bazelisk; it reads `.bazelversion` |
| Test | `bazel test //...` | Go tools (hex2uf2, gen_esp32part), UF2 end to end |
| Example | `tests/run_examples.sh multi_board` | Every catalogue board built and byte-checked; slow (five cores) |
| Fixture errors | `tests/extension_errors_test.sh` | The `tests/fixtures/` workspaces that must fail |
| Format | `buildifier` on the files the change touched | Never reformat the whole repo |

## Judgment Boundaries

**NEVER**
- Let a toolchain fall back to the host compiler, headers or libc. Keep
  `--repo_env=BAZEL_DO_NOT_DETECT_CPP_TOOLCHAIN=1`
- Hardcode `external/<repo>/…` paths or this module's scoped toolchain names —
  use `Label`s and `//platformio/private:cc_target.bzl`
- Add fallbacks without explicit developer consent
- Use `--no-verify` when committing or pushing
- Edit a board's BUILD file except for the documented post-generation edits
  (`docs/boards.md`); regenerate with `board_gen`

**ASK**
- Before adding an external dependency (`bazel_dep`, a compiler or core archive)
- Before deleting files that are not part of the planned change

**ALWAYS**
- Pin every downloaded archive with `sha256`
- Keep shell scripts POSIX and macOS-compatible
- Add a new board to `examples/multi_board` with its image checks
