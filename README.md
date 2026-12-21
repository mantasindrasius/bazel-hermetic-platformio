# bazel_hermetic_platformio

Bazel rules that build PlatformIO-style firmware hermetically: a PlatformIO
**env** — `board = …`, `framework = arduino`, `build_flags`, `lib_deps`,
`build_type` — becomes one `pio_firmware` target, and the board brings what
its PlatformIO development platform would: the cross toolchain, the Arduino
framework package, and the flash images (merged/app `.bin` for the ESP32
family, `.hex` + `.uf2` for nRF52, `.hex` + `.bin` for STM32). No PlatformIO,
Python or host compiler is involved: every compiler, core and tool is a pinned
archive.

It is a thin layer on two modules:

- [bazel_cc_hermetic](https://github.com/mantasindrasius/bazel-cc-hermetic)
  — the C/C++ toolchains. This module declares the platforms' compilers as
  **its own cc tags**, so a consumer declares none.
- [bazel_arduino_framework](https://github.com/mantasindrasius/bazel-arduino-framework)
  — `board_gen` (the cores' BUILD files), `arduino_project`, `arduino_library`
  and the ESP32 image rules. This module adds the board catalogue, the
  framework packages, the ESP32-S2/S3 and UF2 image rules, and the env macro.

| PlatformIO | Here |
|---|---|
| development platform (`espressif32@6.11.0`, …) | toolchain cc tags in `MODULE.bazel` + framework package archives (`platformio/private/packages.bzl`) |
| `board = <id>` | `pio_firmware(board = <id>)`, an entry of `BOARDS` (`platformio/boards.bzl`) |
| `[env:name]` | `pio_firmware(name = …)` |
| `build_src_filter` | `srcs` |
| `build_flags` | `copts` / `defines` / `linkopts` |
| `lib_deps` | `deps` (`arduino_library` repositories; see below) |
| `build_type = release` / `debug` | `build_type` (release: `-Os`, section GC — PlatformIO's default) |
| `board_build.partitions`, `board_build.f_flash`, … | `partitions_csv`, `flash_freq`, `flash_mode`, `flash_size` |
| an `extra_scripts` patch of the framework | `platformio.patch(board = …, patches = […])` |

## Boards

| Board id | Platform | MCU | cc.target | Images |
|---|---|---|---|---|
| `heltec_wifi_lora_32_V3` | espressif32 6.11.0 (arduino-esp32 2.0.17) | ESP32-S3 | `esp32s3` | `<name>` merged `.bin`, `<name>_app`, `<name>_ota` |
| `lolin_s2_mini` | espressif32 6.11.0 (arduino-esp32 2.0.17) | ESP32-S2 | `esp32s2` | `<name>` merged `.bin`, `<name>_app`, `<name>_ota` |
| `esp32dev` | espressif32 6.11.0 (arduino-esp32 2.0.17) | ESP32 | `esp32` | `<name>` merged `.bin`, `<name>_app`, `<name>_upload`, `<name>_ota` |
| `adafruit_feather_nrf52840` | nordicnrf52 (Adafruit nRF52 1.7.0) | nRF52840 | `nrf52840` | `<name>` `.hex`, `<name>_uf2` |
| `disco_f407vg` | ststm32 19.1.0 (STM32duino 2.10.1) | STM32F407VG | `stm32f4` | `<name>` `.hex`, `<name>_bin` |

Toolchains: xtensa gcc 8.4.0 (esp-2021r2-patch5, what espressif32 6.11.0
ships) for the ESP32 family; xPack arm-none-eabi gcc 15.2.1 for the ARM
boards. Linux x86_64 hosts only, for now (the esptool archive also covers
macOS). See [`docs/boards.md`](docs/boards.md) for how a board is added.

## Quick start

```python
# MODULE.bazel
module(name = "my_firmware", version = "0.0.0")

# All three are git-only (not on the BCR); a git_override applies only in the
# root module, so a consumer repeats them.
bazel_dep(name = "bazel_hermetic_platformio", version = "0.0.0")
git_override(
    module_name = "bazel_hermetic_platformio",
    remote = "https://github.com/mantasindrasius/bazel-hermetic-platformio.git",
    commit = "<commit>",
)

bazel_dep(name = "bazel_cc_hermetic", version = "0.0.0")
git_override(
    module_name = "bazel_cc_hermetic",
    remote = "https://github.com/mantasindrasius/bazel-cc-hermetic.git",
    commit = "b7d08c050f69ff80b3ee66dc7b5e1ef5fdaa93e2",  # or later: needs non-root cc tags
)

bazel_dep(name = "bazel_arduino_framework", version = "0.0.0")
git_override(
    module_name = "bazel_arduino_framework",
    remote = "https://github.com/mantasindrasius/bazel-arduino-framework.git",
    commit = "6a57c868dcab66025233612b7552085bfd121ca4",
)
```

```python
# BUILD.bazel
load("@bazel_hermetic_platformio//platformio:defs.bzl", "pio_firmware")

pio_firmware(
    name = "node",
    board = "heltec_wifi_lora_32_V3",
    srcs = ["src/main.cpp"],
    copts = ["-DLORA_FREQ=869.618"],
    deps = ["@radiolib"],
)
```

```sh
bazel build //:node        # bazel-bin/node.bin (merged, flash at 0x0) and //:node_app
bazel run //:node_ota      # network OTA of the app image
```

Put `common --repo_env=BAZEL_DO_NOT_DETECT_CPP_TOOLCHAIN=1` in your
`.bazelrc`: nothing but the declared archives is used.

### Libraries (`lib_deps`)

Declare a library as an `http_archive` whose BUILD file is an
`arduino_library` on this module's portable framework aliases; it then
compiles against the core of whichever board links it:

```python
http_archive(
    name = "radiolib",
    build_file_content = """
load("@bazel_arduino_framework//arduino:defs.bzl", "arduino_library")
arduino_library(
    name = "radiolib",
    deps = [
        "@bazel_hermetic_platformio//platformio/framework:core",
        "@bazel_hermetic_platformio//platformio/framework:SPI",
    ],
    visibility = ["//visibility:public"],
)
""",
    sha256 = "…",
    strip_prefix = "RadioLib-7.8.1",
    urls = ["https://github.com/jgromes/RadioLib/archive/refs/tags/7.8.1.tar.gz"],
)
```

`//platformio/framework:` has `core`, `SPI` and `Wire` on every board and
`WiFi`, `FS` on the ESP32 family. A board's other framework libraries
(`BLE`, `Update`, `Bluefruit52Lib`, …) and files (partition CSVs) are in the
board's repository — import it under any name:

```python
platformio = use_extension("@bazel_hermetic_platformio//platformio:extensions.bzl", "platformio")
use_repo(platformio, esp32_core = "pio_heltec_wifi_lora_32_V3")
# deps = ["@esp32_core//:BLE"], partitions_csv = "@esp32_core//:tools/partitions/huge_app.csv"
```

## Toolchain names

bazel_cc_hermetic scopes a non-root module's cc tags as
`<module>__<name>`, so the targets this module declares are
`bazel_hermetic_platformio__esp32s3` and so on when you consume it (and bare
when it is the root, as in its own tests). `pio_cc_target("esp32s3")` in
`defs.bzl` returns the name in effect, for a `cc_target_binary` of your own.
To use your own toolchain for a board instead, drop this module's cc tags with
`cc.exclude_module(name = "bazel_hermetic_platformio")` and declare a
`cc.target` with the bare name (`esp32s3`, …).

## Layout

```
MODULE.bazel                the toolchains (cc tags), the extension, esptool
platformio/defs.bzl         pio_firmware, pio_esp_image, pio_uf2_image, BOARDS
platformio/boards.bzl       the board catalogue
platformio/extensions.bzl   the `platformio` extension: framework packages, patches
platformio/boards/          the boards' checked-in board_gen output
platformio/packages/        BUILD files of the cores' support packages
platformio/framework/       the portable framework library aliases
platformio/uf2/             hex2uf2 (Go)
platformio/esppart/         gen_esp32part (Go)
tests/                      the root module's tests, run_examples.sh
examples/multi_board/       every catalogue board built and byte-checked
```

## Tests

```sh
bazel test //...                         # Go tools, UF2 end to end
tests/run_examples.sh multi_board        # all five boards: build + image checks
```

CI (`.github/workflows/ci.yml`) runs both on every push and PR.
