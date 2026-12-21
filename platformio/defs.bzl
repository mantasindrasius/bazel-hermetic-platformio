"""Public rules of bazel_hermetic_platformio.

`pio_firmware` is a PlatformIO env as one Bazel macro: `board = <id>` picks
the toolchain, the Arduino framework package and the flash images exactly as
the board's PlatformIO platform builder would; `build_type` adds PlatformIO's
release/debug flags; everything else is the env's own sources, flags and
libraries.
"""

load("@bazel_arduino_framework//arduino:defs.bzl", "arduino_objcopy_image", "arduino_ota", "arduino_project")
load("//platformio:boards.bzl", _BOARDS = "BOARDS", _pio_board = "pio_board")
load("//platformio/private:cc_target.bzl", _cc_target = "cc_target", _cc_target_constraint = "cc_target_constraint", _cc_target_objcopy = "cc_target_objcopy")
load("//platformio/private:esp_image.bzl", _pio_esp_image = "pio_esp_image")
load("//platformio/private:uf2.bzl", _pio_uf2_image = "pio_uf2_image")

visibility("public")

BOARDS = _BOARDS
pio_board = _pio_board
pio_cc_target = _cc_target
pio_cc_target_constraint = _cc_target_constraint
pio_esp_image = _pio_esp_image
pio_uf2_image = _pio_uf2_image

# PlatformIO's `build_type`: the flags its platform builders add to every
# project source (release is the default), and the link flags.
BUILD_TYPES = {
    "release": struct(
        copts = ["-Os", "-ffunction-sections", "-fdata-sections"],
        linkopts = ["-Wl,--gc-sections"],
    ),
    "debug": struct(
        copts = ["-Og", "-g2", "-ggdb2", "-ffunction-sections", "-fdata-sections"],
        linkopts = ["-Wl,--gc-sections"],
    ),
}

def _board_file(entry, path):
    # Canonical label string: valid in the caller's package whatever its repo
    # mapping, and still a string for arduino_project's label arithmetic.
    return str(Label("@{}//:{}".format(entry.repo, path)))

def pio_firmware(
        name,
        board,
        srcs,
        deps = [],
        copts = [],
        linkopts = [],
        build_type = "release",
        partitions_csv = None,
        flash_mode = None,
        flash_freq = None,
        flash_size = None,
        visibility = None,
        tags = [],
        **kwargs):
    """A PlatformIO env: one board, its sources and libraries, and its flash images.

    Expands to plain, individually usable targets (the `_sketch`/`_elf` pair is
    bazel_arduino_framework's `arduino_project`):

    - `<name>_sketch`: the cc_binary of `srcs` + the board's framework core (and the
      framework libraries every link of it needs, e.g. STM32's SrcWrapper) + `deps`
      (tagged `manual`: it only links under the board's toolchain)
    - `<name>_elf`: the ELF, built with the board's cc.target toolchain
    - by the board's image kind:
      - ESP32 (`esp32dev`): `<name>` (merged .bin), `<name>_app` (app .bin),
        `<name>_upload` (bazel run, serial) and `<name>_ota` — the framework's rules
      - ESP32-S2/S3: `<name>` (merged .bin), `<name>_app` and `<name>_ota`
      - nRF52: `<name>` (.hex) and `<name>_uf2`
      - STM32: `<name>` (.hex) and `<name>_bin`

    Args:
      name: the env name.
      board: a catalogue board id (see `BOARDS`), as `board =` in platformio.ini.
      srcs: the env's sources (`build_src_filter` resolved to files; `.ino` allowed).
      deps: libraries (`lib_deps`): cc_library / arduino_library targets, and any
        framework library of the board (`@<board repo>//:<Library>`).
      copts: the env's `build_flags` that are compile options.
      linkopts: the env's link flags.
      build_type: "release" (PlatformIO's default) or "debug".
      partitions_csv: ESP only: the partition CSV (`board_build.partitions`); the
        board's default otherwise.
      flash_mode: ESP only: `board_build.flash_mode`; the board's default otherwise.
      flash_freq: ESP only: `board_build.f_flash`; the board's default otherwise.
      flash_size: ESP only: `board_upload.flash_size`; the board's default otherwise.
      visibility: visibility of every generated target.
      tags: tags of every generated target.
      **kwargs: passed to the sketch's cc_binary (`defines`, `additional_linker_inputs`, …).
    """
    entry = _pio_board(board)
    if build_type not in BUILD_TYPES:
        fail("pio_firmware: unknown build_type '{}'; expected one of: {}".format(
            build_type,
            ", ".join(sorted(BUILD_TYPES.keys())),
        ))
    flags = BUILD_TYPES[build_type]
    target = _cc_target(entry.cc_target)
    core = _board_file(entry, "core")
    common = dict(
        name = name,
        srcs = srcs,
        target = target,
        core = core,
        deps = [_board_file(entry, lib) for lib in entry.core_libraries] + list(deps),
        copts = list(copts) + flags.copts,
        linkopts = list(linkopts) + flags.linkopts,
        visibility = visibility,
        tags = tags,
    )
    common.update(kwargs)

    if entry.image in ("esp32", "esp32xx"):
        esp = entry.esp
        image = dict(
            bootloader = _board_file(entry, esp.bootloader),
            partitions_csv = partitions_csv or _board_file(entry, esp.partitions_csv),
            boot_app0 = _board_file(entry, esp.boot_app0),
            flash_mode = flash_mode or esp.flash_mode,
            flash_freq = flash_freq or esp.flash_freq,
            flash_size = flash_size or esp.flash_size,
        )
        if entry.image == "esp32":
            arduino_project(chip = esp.chip, image_format = "esp", **(common | image))
            return
        arduino_project(image_format = "none", **common)
        _pio_esp_image(
            name = name,
            binary = ":" + name + "_elf",
            chip = esp.chip,
            bootloader_offset = esp.bootloader_offset,
            visibility = visibility,
            tags = tags,
            **image
        )
        _pio_esp_image(
            name = name + "_app",
            binary = ":" + name + "_elf",
            chip = esp.chip,
            merge = False,
            flash_mode = image["flash_mode"],
            flash_freq = image["flash_freq"],
            flash_size = image["flash_size"],
            visibility = visibility,
            tags = tags,
        )
        arduino_ota(
            name = name + "_ota",
            firmware = ":" + name + "_app",
            visibility = visibility,
            tags = tags,
        )
        return

    for attr, value in (("partitions_csv", partitions_csv), ("flash_mode", flash_mode), ("flash_freq", flash_freq), ("flash_size", flash_size)):
        if value != None:
            fail("pio_firmware: `{}` applies to ESP boards only; '{}' is a {} board".format(attr, board, entry.image))

    arduino_project(image_format = "hex", **common)
    if entry.image == "nrf52":
        _pio_uf2_image(
            name = name + "_uf2",
            hex = ":" + name,
            family = entry.uf2_family,
            visibility = visibility,
            tags = tags,
        )
    elif entry.image == "stm32":
        arduino_objcopy_image(
            name = name + "_bin",
            binary = ":" + name + "_elf",
            format = "bin",
            objcopy = _cc_target_objcopy(entry.cc_target),
            visibility = visibility,
            tags = tags,
        )
    else:
        fail("pio_firmware: board '{}' has unknown image kind '{}'".format(board, entry.image))
