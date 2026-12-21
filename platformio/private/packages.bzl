"""The framework packages the platformio extension fetches, pinned by sha256.

Each board's framework repository is the board's Arduino core archive with the
board's checked-in board_gen output as its BUILD file (several boards share
one archive: the repository cache downloads it once). The support packages
are the libraries and tools the cores' BUILD files name.
"""

visibility("//platformio/...")

_ESP32_2_0_17 = struct(
    sha256 = "1f8658d4b18a8001ce782142ad08164af2991d70b83a147c3437a6ee30a9b225",
    strip_prefix = "esp32-2.0.17",
    urls = ["https://github.com/espressif/arduino-esp32/releases/download/2.0.17/esp32-2.0.17.zip"],
)

# board -> archive. framework-arduinoespressif32 3.20017.241212 (what
# espressif32 6.11.0 resolves) is arduino-esp32 2.0.17.
BOARD_ARCHIVES = {
    "heltec_wifi_lora_32_V3": _ESP32_2_0_17,
    "lolin_s2_mini": _ESP32_2_0_17,
    "esp32dev": _ESP32_2_0_17,
    # framework-arduinoadafruitnrf52 1.10700.0 is Adafruit nRF52 1.7.0.
    "adafruit_feather_nrf52840": struct(
        sha256 = "f63a9b8bb4df365ded5393c6a105bd6a86a94c26b2d3c743e69d6b81862f21e4",
        strip_prefix = "Adafruit_nRF52_Arduino-1.7.0",
        urls = ["https://github.com/adafruit/Adafruit_nRF52_Arduino/archive/refs/tags/1.7.0.tar.gz"],
    ),
    # STM32duino 2.10.1 (the framework-arduinoststm32 ststm32 19.1.0 resolves).
    "disco_f407vg": struct(
        sha256 = "fd0f04725f055b11e557310d44ed0ef27ecd7c31bd415416603be257f781930a",
        strip_prefix = "Arduino_Core_STM32-2.10.1",
        urls = ["https://github.com/stm32duino/Arduino_Core_STM32/archive/2.10.1.zip"],
    ),
}

# repository name -> archive + BUILD file (under //platformio/packages).
# GitHub's tag archive of the Adafruit core has no submodules: the two
# libraries its submodules point at are pinned at the commits the 1.7.0 tag
# records.
SUPPORT_PACKAGES = {
    "pio_adafruit_tinyusb": struct(
        build_file = "adafruit_tinyusb.BUILD",
        sha256 = "aabb70bb91d735849fdd415b422ddeb04bd62f6936eacf84e11a2d1eb9380a52",
        strip_prefix = "Adafruit_TinyUSB_Arduino-9806375c607413b5efcd4fcceef03480e47ce442",
        urls = ["https://github.com/adafruit/Adafruit_TinyUSB_Arduino/archive/9806375c607413b5efcd4fcceef03480e47ce442.tar.gz"],
    ),
    "pio_adafruit_nrfcrypto": struct(
        build_file = "adafruit_nrfcrypto.BUILD",
        sha256 = "7d037b34869d6991a57aa27a6a981db0a5f38b2a23a98c8e7b65bd3d3ac63867",
        strip_prefix = "Adafruit_nRFCrypto-2be11062ac56cf75a9a8b8ed087ad495421403f4",
        urls = ["https://github.com/adafruit/Adafruit_nRFCrypto/archive/2be11062ac56cf75a9a8b8ed087ad495421403f4.tar.gz"],
    ),
    "pio_cmsis_6": struct(
        build_file = "cmsis_6.BUILD",
        sha256 = "331df74000876b8fb07933658cbf402c4d9f831b429258792d2c34ab5a6c5bf7",
        strip_prefix = "CMSIS_6-6.3.0",
        urls = ["https://github.com/ARM-software/CMSIS_6/archive/refs/tags/v6.3.0.tar.gz"],
    ),
}
