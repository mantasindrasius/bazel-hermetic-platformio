"""ESP32-S2 / ESP32-S3 flash images: the app image and the merged image.

The framework's arduino_firmware writes the classic ESP32 layout only
(`--chip esp32`, bootloader at 0x1000). PlatformIO's espressif32 builder
writes the S2/S3 images with the same esptool calls at the chip's own
offsets: bootloader at `bootloader_offset` (0x1000 on the S2, 0x0 on the S3),
partition table at 0x8000, boot_app0 at 0xe000, app at 0x10000. This rule
reproduces them with the hermetic esptool v5.7.0 and the partition-table tool
of this module.
"""

visibility("//platformio/...")

def _esptool_flash_args(ctx):
    return [
        "--flash-mode",
        ctx.attr.flash_mode,
        "--flash-freq",
        ctx.attr.flash_freq,
        "--flash-size",
        ctx.attr.flash_size,
    ]

def _elf2image(ctx, elf, out, app):
    args = ["--chip", ctx.attr.chip, "elf2image"] + _esptool_flash_args(ctx)
    if app:
        # The app image carries its SHA256 at 0xb0, as PlatformIO's firmware.bin
        # build writes it; the prebuilt bootloader ELF does not.
        args += ["--elf-sha256-offset", "0xb0"]
    args += ["--output", out.path, elf.path]
    ctx.actions.run(
        inputs = [elf],
        outputs = [out],
        executable = ctx.executable._esptool,
        arguments = args,
        mnemonic = "PioEspElf2Image",
        progress_message = "esptool elf2image %s: %s" % (ctx.attr.chip, elf.short_path),
    )

def _pio_esp_image_impl(ctx):
    if not ctx.attr.merge:
        app = ctx.actions.declare_file(ctx.label.name + ".bin")
        _elf2image(ctx, ctx.file.binary, app, app = True)
        return [DefaultInfo(files = depset([app]))]

    for attr in ("bootloader", "partitions_csv", "boot_app0"):
        if getattr(ctx.file, attr) == None:
            fail("pio_esp_image: a merged image needs `%s`" % attr)

    app = ctx.actions.declare_file(ctx.label.name + ".app.bin")
    _elf2image(ctx, ctx.file.binary, app, app = True)

    bootloader = ctx.actions.declare_file(ctx.label.name + ".bootloader.bin")
    _elf2image(ctx, ctx.file.bootloader, bootloader, app = False)

    partitions = ctx.actions.declare_file(ctx.label.name + ".partitions.bin")
    ctx.actions.run(
        inputs = [ctx.file.partitions_csv],
        outputs = [partitions],
        executable = ctx.executable._parttool,
        arguments = [ctx.file.partitions_csv.path, partitions.path],
        mnemonic = "PioEspPartitions",
        progress_message = "gen_esp32part: %s" % ctx.file.partitions_csv.short_path,
    )

    merged = ctx.actions.declare_file(ctx.label.name + ".bin")
    ctx.actions.run(
        inputs = [bootloader, partitions, ctx.file.boot_app0, app],
        outputs = [merged],
        executable = ctx.executable._esptool,
        arguments = ["--chip", ctx.attr.chip, "merge-bin"] + _esptool_flash_args(ctx) + [
            "--output",
            merged.path,
            ctx.attr.bootloader_offset,
            bootloader.path,
            "0x8000",
            partitions.path,
            "0xe000",
            ctx.file.boot_app0.path,
            "0x10000",
            app.path,
        ],
        mnemonic = "PioEspMergeBin",
        progress_message = "esptool merge-bin %s: %s" % (ctx.attr.chip, merged.short_path),
    )
    return [DefaultInfo(files = depset([merged]))]

pio_esp_image = rule(
    implementation = _pio_esp_image_impl,
    doc = "An ESP32-S2/S3 flash image from a sketch ELF: merged at 0x0 (`merge = True`) or the app image alone.",
    attrs = {
        "binary": attr.label(allow_single_file = True, mandatory = True, doc = "The sketch ELF (e.g. a cc_target_binary)."),
        "chip": attr.string(mandatory = True, values = ["esp32s2", "esp32s3"]),
        "merge": attr.bool(default = True, doc = "True: bootloader, partitions, boot_app0 and app in one image at 0x0. False: the app image alone (what OTA sends)."),
        "bootloader": attr.label(allow_single_file = True, doc = "The core's bootloader ELF for the flash mode/frequency."),
        "bootloader_offset": attr.string(default = "0x0", values = ["0x0", "0x1000"]),
        "partitions_csv": attr.label(allow_single_file = True, doc = "The partition table CSV."),
        "boot_app0": attr.label(allow_single_file = True, doc = "tools/partitions/boot_app0.bin of the core."),
        "flash_mode": attr.string(default = "dio", values = ["qio", "qout", "dio", "dout"]),
        "flash_freq": attr.string(default = "80m", values = ["80m", "40m", "26m", "20m"]),
        "flash_size": attr.string(default = "4MB"),
        "_esptool": attr.label(
            default = "//platformio/private:esptool",
            executable = True,
            cfg = "exec",
            allow_single_file = True,
        ),
        "_parttool": attr.label(
            default = "//platformio/esppart/cmd/gen_esp32part",
            executable = True,
            cfg = "exec",
        ),
    },
)
