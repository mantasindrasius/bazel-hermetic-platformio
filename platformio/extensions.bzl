"""The `platformio` module extension: the framework packages of the board catalogue.

It creates one repository per catalogue board, `pio_<board>` (the board's
Arduino core archive with the board's checked-in board_gen output as its BUILD
file), and the support packages those BUILD files name (`pio_cmsis_6`,
`pio_adafruit_tinyusb`, `pio_adafruit_nrfcrypto`). Repositories are fetched
only when a build needs them.

A consumer imports the board repositories it names directly, under any name:

    pio = use_extension("@bazel_hermetic_platformio//platformio:extensions.bzl", "platformio")
    use_repo(pio, esp32_core = "pio_heltec_wifi_lora_32_V3")

and the root module may patch a board's framework package, which is what a
PlatformIO `extra_scripts` patch of the framework does:

    pio.patch(
        board = "adafruit_feather_nrf52840",
        patches = ["//patches:bluefruit.patch"],
        patch_args = ["-p1"],
    )
"""

load("@bazel_tools//tools/build_defs/repo:http.bzl", "http_archive")
load("//platformio:boards.bzl", "BOARDS")
load("//platformio/private:packages.bzl", "BOARD_ARCHIVES", "SUPPORT_PACKAGES")

_patch = tag_class(
    doc = "Patches applied to one board's framework package (root module only).",
    attrs = {
        "board": attr.string(mandatory = True, doc = "A catalogue board id."),
        "patches": attr.label_list(mandatory = True, doc = "Patch files, applied in order."),
        "patch_args": attr.string_list(default = ["-p0"], doc = "Arguments to `patch`."),
    },
)

def _collect_patches(modules):
    patches = {}
    for mod in modules:
        for tag in mod.tags.patch:
            if not mod.is_root:
                fail("platformio: module '{}' uses platformio.patch; only the root module may patch a framework package".format(mod.name))
            if tag.board not in BOARDS:
                fail("platformio.patch: unknown board '{}'; this module knows: {}".format(
                    tag.board,
                    ", ".join(sorted(BOARDS.keys())),
                ))
            if tag.board in patches:
                fail("platformio.patch: board '{}' is patched twice; list every patch in one tag".format(tag.board))
            patches[tag.board] = tag
    return patches

def _platformio_impl(module_ctx):
    patches = _collect_patches(module_ctx.modules)

    for board, entry in BOARDS.items():
        archive = BOARD_ARCHIVES[board]
        kwargs = {}
        if board in patches:
            kwargs["patches"] = patches[board].patches
            kwargs["patch_args"] = patches[board].patch_args
        http_archive(
            name = entry.repo,
            build_file = Label("//platformio/boards:{}.BUILD".format(board)),
            sha256 = archive.sha256,
            strip_prefix = archive.strip_prefix,
            urls = archive.urls,
            **kwargs
        )

    for name, pkg in SUPPORT_PACKAGES.items():
        http_archive(
            name = name,
            build_file = Label("//platformio/packages:" + pkg.build_file),
            sha256 = pkg.sha256,
            strip_prefix = pkg.strip_prefix,
            urls = pkg.urls,
        )

    return module_ctx.extension_metadata(reproducible = True)

platformio = module_extension(
    implementation = _platformio_impl,
    tag_classes = {"patch": _patch},
    doc = "The framework packages (Arduino cores and their support libraries) of the board catalogue.",
)
