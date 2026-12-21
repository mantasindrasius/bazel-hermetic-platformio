# Adafruit nRFCrypto, the submodule the Adafruit nRF52 core's
# libraries/Adafruit_nRFCrypto points at. Its library.properties links the
# precompiled CryptoCell archive (ldflags=-lnrf_cc310_0.9.13-no-interrupts);
# Bazel states it as a cc_import.
load("@rules_cc//cc:cc_import.bzl", "cc_import")
load("@rules_cc//cc:cc_library.bzl", "cc_library")

package(default_visibility = ["//visibility:public"])

cc_import(
    name = "cc310",
    static_library = "src/cortex-m4/fpv4-sp-d16-hard/libnrf_cc310_0.9.13-no-interrupts.a",
)

cc_library(
    name = "nrfcrypto",
    srcs = glob(["src/**/*.c", "src/**/*.cpp"], allow_empty = True),
    hdrs = glob(["src/**/*.h"], allow_empty = True),
    includes = ["src"],
    deps = [
        ":cc310",
        "@pio_adafruit_feather_nrf52840//:core_headers",
        "@pio_adafruit_tinyusb//:tinyusb",
    ],
)
