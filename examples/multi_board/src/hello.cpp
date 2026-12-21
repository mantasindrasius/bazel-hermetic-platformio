#include <Arduino.h>

static const char kBanner[] = "bazel-hermetic-platformio example " PIO_EXAMPLE_BOARD;

void setup() {
  Serial.begin(115200);
}

void loop() {
  Serial.println(kBanner);
  delay(1000);
}
