"""UF2 images from Intel HEX: what PlatformIO's nordicnrf52 builder's uf2conv step writes."""

visibility("//platformio/...")

def _pio_uf2_image_impl(ctx):
    out = ctx.actions.declare_file(ctx.label.name + ".uf2")
    ctx.actions.run(
        inputs = [ctx.file.hex],
        outputs = [out],
        executable = ctx.executable._hex2uf2,
        arguments = ["--family", ctx.attr.family, ctx.file.hex.path, out.path],
        mnemonic = "PioUf2",
        progress_message = "hex2uf2 %s: %s" % (ctx.attr.family, ctx.file.hex.short_path),
    )
    return [DefaultInfo(files = depset([out]))]

pio_uf2_image = rule(
    implementation = _pio_uf2_image_impl,
    doc = "A UF2 image of an Intel HEX image, block for block as Microsoft's uf2conv.py writes it.",
    attrs = {
        "hex": attr.label(allow_single_file = [".hex"], mandatory = True),
        "family": attr.string(mandatory = True, doc = "The UF2 family id, e.g. 0xADA52840 for the nRF52840."),
        "_hex2uf2": attr.label(
            default = "//platformio/uf2/cmd/hex2uf2",
            executable = True,
            cfg = "exec",
        ),
    },
)
