# ARM CMSIS 6 core headers: the CMSIS tool the nRF52 and STM32 cores name
# (CMSIS-5.7.0 / CMSIS-5.9.0 in platform.txt; CMSIS 6 keeps the Core/Include API).
load("@rules_cc//cc:cc_library.bzl", "cc_library")

package(default_visibility = ["//visibility:public"])

cc_library(
    name = "cmsis",
    hdrs = glob(["CMSIS/Core/Include/**/*.h"]),
    includes = ["CMSIS/Core/Include"],
)
