# Adafruit TinyUSB for Arduino, the submodule the Adafruit nRF52 core's
# libraries/Adafruit_TinyUSB_Arduino points at. Compiled the way arduino-cli
# compiles the library (every source under src/, 1.5 layout include dirs plus
# src/arduino) against the core's headers-only view.
load("@rules_cc//cc:cc_library.bzl", "cc_library")

package(default_visibility = ["//visibility:public"])

cc_library(
    name = "tinyusb",
    srcs = glob(["src/**/*.c", "src/**/*.cpp"]),
    hdrs = glob(["src/**/*.h"]),
    includes = ["src", "src/arduino"],
    deps = ["@pio_adafruit_feather_nrf52840//:core_headers"],
)
