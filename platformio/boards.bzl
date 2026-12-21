"""The board catalogue: PlatformIO board ids and what building for them takes.

A board here is what `board = <id>` means in a `platformio.ini` env: the
PlatformIO development platform it belongs to, the MCU, the Arduino framework
package (its repository and the board_gen output for the board), the
module-scoped `cc.target` whose toolchain compiles for it, and the flash-image
settings PlatformIO's platform builder uses for it.

`pio_firmware(board = <id>)` reads one entry; `BOARDS` is public so a
consumer can list or check the catalogue.
"""

visibility("public")

# Fields of an entry:
#   platform     PlatformIO development platform (and the version whose
#                toolchain + framework package this entry reproduces)
#   mcu          the board's MCU
#   arduino_board  the Arduino core's boards.txt id board_gen was run with
#   cc_target    the cc.target (declared in this module's MODULE.bazel; the
#                name is module-scoped when this module is not the root)
#   repo         the platformio extension's repository of the framework
#                package generated for this board
#   image        "esp32" (merged + app .bin, the framework's esp32 image rules),
#                "esp32xx" (merged + app .bin for ESP32-S2/S3, this module's rule),
#                "nrf52" (.hex + .uf2), "stm32" (.hex + .bin)
#   framework_libraries  the portable framework libraries the board's core
#                ships, exposed as //platformio/framework:<name>
#   core_libraries  framework libraries every link of the core needs beside
#                `core` (PlatformIO's builder adds them; pio_firmware does)
#   esp          esp32/esp32xx only: chip, bootloader offset, the core-relative
#                bootloader ELF, partition CSV and boot_app0, and flash settings
#   uf2_family   nrf52 only: the UF2 family id
BOARDS = {
    "heltec_wifi_lora_32_V3": struct(
        platform = "espressif32@6.11.0",
        mcu = "esp32s3",
        arduino_board = "heltec_wifi_lora_32_V3",
        cc_target = "esp32s3",
        repo = "pio_heltec_wifi_lora_32_V3",
        image = "esp32xx",
        framework_libraries = ["core", "SPI", "Wire", "WiFi", "FS"],
        core_libraries = [],
        esp = struct(
            chip = "esp32s3",
            bootloader_offset = "0x0",
            bootloader = "tools/sdk/esp32s3/bin/bootloader_qio_80m.elf",
            partitions_csv = "tools/partitions/default_8MB.csv",
            boot_app0 = "tools/partitions/boot_app0.bin",
            flash_mode = "dio",
            flash_freq = "80m",
            flash_size = "8MB",
        ),
        uf2_family = None,
    ),
    "lolin_s2_mini": struct(
        platform = "espressif32@6.11.0",
        mcu = "esp32s2",
        arduino_board = "lolin_s2_mini",
        cc_target = "esp32s2",
        repo = "pio_lolin_s2_mini",
        image = "esp32xx",
        framework_libraries = ["core", "SPI", "Wire", "WiFi", "FS"],
        core_libraries = [],
        esp = struct(
            chip = "esp32s2",
            bootloader_offset = "0x1000",
            bootloader = "tools/sdk/esp32s2/bin/bootloader_dio_80m.elf",
            partitions_csv = "tools/partitions/default.csv",
            boot_app0 = "tools/partitions/boot_app0.bin",
            flash_mode = "dio",
            flash_freq = "80m",
            flash_size = "4MB",
        ),
        uf2_family = None,
    ),
    "esp32dev": struct(
        platform = "espressif32@6.11.0",
        mcu = "esp32",
        arduino_board = "esp32",
        cc_target = "esp32",
        repo = "pio_esp32dev",
        image = "esp32",
        framework_libraries = ["core", "SPI", "Wire", "WiFi", "FS"],
        core_libraries = [],
        esp = struct(
            chip = "esp32",
            bootloader_offset = "0x1000",
            bootloader = "tools/sdk/esp32/bin/bootloader_dio_80m.elf",
            partitions_csv = "tools/partitions/default.csv",
            boot_app0 = "tools/partitions/boot_app0.bin",
            flash_mode = "dio",
            flash_freq = "80m",
            flash_size = "4MB",
        ),
        uf2_family = None,
    ),
    "adafruit_feather_nrf52840": struct(
        platform = "nordicnrf52 (framework-arduinoadafruitnrf52 1.10700.0)",
        mcu = "nrf52840",
        arduino_board = "feather52840",
        cc_target = "nrf52840",
        repo = "pio_adafruit_feather_nrf52840",
        image = "nrf52",
        framework_libraries = ["core", "SPI", "Wire"],
        core_libraries = [],
        esp = None,
        uf2_family = "0xADA52840",
    ),
    "disco_f407vg": struct(
        platform = "ststm32@19.1.0 (STM32duino 2.10.1)",
        mcu = "stm32f407vgt6",
        arduino_board = "Disco (pnum=DISCO_F407VG)",
        cc_target = "stm32f4",
        repo = "pio_disco_f407vg",
        image = "stm32",
        framework_libraries = ["core", "SPI", "Wire"],
        # The core's HardwareSerial/board objects call SrcWrapper's uart_*,
        # pinmap_* and SystemInit (the core <-> SrcWrapper cycle).
        core_libraries = ["SrcWrapper"],
        esp = None,
        uf2_family = None,
    ),
}

def pio_board(board):
    """The catalogue entry of `board`; fails with the known ids when it is unknown."""
    if board not in BOARDS:
        fail("unknown PlatformIO board '{}'; this module knows: {}".format(
            board,
            ", ".join(sorted(BOARDS.keys())),
        ))
    return BOARDS[board]
