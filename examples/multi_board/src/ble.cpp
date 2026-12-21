#include <Arduino.h>
#include <bluefruit.h>

void setup() {
  Bluefruit.begin();
  Bluefruit.setName("bazel-hermetic-platformio");
  Bluefruit.Advertising.addFlags(BLE_GAP_ADV_FLAGS_LE_ONLY_GENERAL_DISC_MODE);
  Bluefruit.Advertising.addName();
  Bluefruit.Advertising.start(0);
}

void loop() {
  delay(1000);
}
