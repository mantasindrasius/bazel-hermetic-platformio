# Boards: the catalogue, and how a board is added

A catalogue board is three things that must agree:

1. **An entry in `platformio/boards.bzl`** — the PlatformIO board id, its
   platform and MCU, the cc.target, the framework repository name
   (`pio_<board>`), the image kind and (ESP) the bootloader, partition CSV,
   boot_app0 and flash settings, or (nRF52) the UF2 family.
2. **The framework package** — the core archive in
   `platformio/private/packages.bzl` (`BOARD_ARCHIVES`), pinned by `sha256`,
   and the board's BUILD file `platformio/boards/<board>.BUILD`.
3. **The toolchain** — a `cc.target` in `MODULE.bazel` (a new compiler needs
   a `cc.archive` + `cc.compiler` too) whose flags are the board_gen target
   snippet of the core.

`platformio/framework` and the `platformio` extension derive everything else
from the catalogue. Add the board to `examples/multi_board` with its image
checks.

## Generating a board's BUILD file

The BUILD files are `board_gen` output (bazel_arduino_framework), checked in
and reviewed, never generated at build time. Each file's header records the
exact command (board, menus, `--tool`, `--submodule`, `--cc-target`). Run it
against the unpacked core archive:

```sh
bazel run @bazel_arduino_framework//arduino:board_gen -- \
  --core <unpacked core> --board heltec_wifi_lora_32_V3 --arch ESP32 \
  --cc-target esp32s3 --out platformio/boards/heltec_wifi_lora_32_V3.BUILD
```

## Post-generation edits

A board_gen re-run drops these; re-apply them (every file's header says so):

- **Toolchain constraint.** board_gen writes
  `"@cc_toolchains//:target_<name>"`; this module's cc.targets are
  module-scoped (`bazel_hermetic_platformio__<name>`) when it is not the
  root, so the files call `cc_target_constraint("<name>")` from
  `//platformio/private:cc_target.bzl` instead (and load it).
- **Support packages.** `--tool` / `--submodule` labels name the extension's
  repositories: `@pio_cmsis_6//:cmsis`, `@pio_adafruit_tinyusb//:tinyusb`,
  `@pio_adafruit_nrfcrypto//:nrfcrypto`.
- **Inter-library deps.** PlatformIO's library dependency finder resolves
  them; Bazel needs them stated: `SPIFFS`/`LittleFS` → `FS`, `ESPmDNS` →
  `WiFi`, nRF `InternalFileSytem` → `Adafruit_LittleFS`, and the like.
- **ESP32 duplicate defines.** The unquoted `ARDUINO_BOARD` /
  `ARDUINO_VARIANT` defines are removed; the quoted forms from
  `platform.txt` win, as in the Arduino build.
- **STM32 `alwayslink`.** board_gen marks all 15 STM32 core libraries
  `alwayslink = True`; only `SrcWrapper` keeps it. Whole-archive linking
  pulled every HAL/LL object into small images (+48%); `SrcWrapper` needs it
  because `core` references its `uart_*`/`pinmap_*` symbols while the archive
  is scanned before `core` (the `core` ↔ `SrcWrapper` cycle).

## Known gaps

- One board per cc.target: `//platformio/framework` selects a board's core by
  the target platform's cc.target, so two boards on one cc.target (two
  ESP32-S3 boards with different variants) need the catalogue to key the
  selection by board instead.
- Linux x86_64 hosts: the compiler archives are declared for linux-x86_64
  only (esptool also has macOS archives).
- ESP32-S2/S3 have no `<name>_upload` target: the framework's
  `arduino_upload` knows `--chip esp32`/`esp8266` only.
- The ESP32-S2/S3 partition table writer (`gen_esp32part`) takes explicit or
  continuing offsets; it does not align an empty first offset the way
  ESP-IDF's tool does.
