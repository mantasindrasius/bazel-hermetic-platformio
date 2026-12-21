"""The module-scoped names of the cc.targets this module declares.

bazel_cc_hermetic scopes a non-root module's cc tags as `<module>__<name>`;
when this module is the root (its own CI and tests) the names stay bare. The
hub's TARGETS tells which one is in effect.
"""

load("@cc_toolchains//:targets.bzl", "TARGETS")

visibility("public")

_SCOPE = "bazel_hermetic_platformio__"

def cc_target(name):
    """The hub name of this module's cc.target `name` (e.g. "esp32s3")."""
    scoped = _SCOPE + name
    if scoped in TARGETS:
        return scoped
    if name in TARGETS:
        return name
    fail("bazel_hermetic_platformio: cc.target '{}' is not in the toolchain hub; it declares: {}".format(
        name,
        ", ".join(TARGETS) or "none",
    ))

def cc_target_constraint(name):
    """The hub's constraint value that marks a platform as cc.target `name`."""
    return Label("@cc_toolchains//:target_" + cc_target(name))

def cc_target_objcopy(name):
    """The objcopy of cc.target `name`'s toolchain."""
    return Label("@cc_toolchains//:objcopy_" + cc_target(name))
