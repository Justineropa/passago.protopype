# PassaGo ESP32-C3 firmware

The sketch uses the separately installed **NimBLE-Arduino 2.6.0** library,
not the Arduino ESP32 Core `BLE.h` API. It was compiled with Arduino ESP32
Core 4.0.0 for `esp32:esp32:esp32c3`.

## Install

In Arduino IDE Library Manager, install:

- NimBLE-Arduino 2.6.0
- Adafruit SSD1306
- Adafruit GFX Library
- Adafruit BusIO

Keep the ESP32 board package at version 4.0.0, select **ESP32C3 Dev Module**,
and enable **USB CDC On Boot** so Serial Monitor and the queue-reset command
use the board's USB port. Then open `passago_esp32.ino`, compile, and upload.

With Arduino CLI, install the same libraries and use:

```text
arduino-cli lib install NimBLE-Arduino@2.6.0
arduino-cli compile --fqbn esp32:esp32:esp32c3:CDCOnBoot=cdc firmware\passago_esp32
arduino-cli upload --fqbn esp32:esp32:esp32c3:CDCOnBoot=cdc --port COM3 firmware\passago_esp32
```

Replace `COM3` with the ESP32's serial port.

## BLE protocol

The service and characteristics retain the PassaGo UUIDs and binary packet
format documented in the firmware source. The 18-byte passenger notification
fits the default ATT MTU. Advertising uses the name **PassaGo button** and
the PassaGo service UUID.

When connected, a newly queued button press is notified immediately after it
is durably stored. Pending events are replayed after notification subscription
and reconnect; the oldest unacknowledged event is retried every two seconds.

## OLED status

The 128x64 display uses a compact status layout with the app link, current
shift/event state, and pending passenger count always visible. Ready, sending,
waiting, and registered states use small non-blocking animations; button input
and BLE processing continue while the display animates.

## Resetting obsolete pending events

Disconnect the app first. Open Serial Monitor at 115200 baud. Send `CLEAR PAX`,
then send `YES` when prompted. This removes only `/queue.bin`; it preserves the
device ID, sequence counter, and shift settings. Use it only when the queued
passenger events are confirmed obsolete.

## Wiring

- Button: GPIO4 to ground, using the internal pull-up.
- OLED: SDA GPIO8, SCL GPIO9, I2C address `0x3C`.
- Verify the exact ESP32-C3 board schematic and pinout before wiring; GPIO4,
  GPIO8, or GPIO9 may be reserved or have board-specific boot/onboard uses.
- BLE startup continues if the OLED is absent; the firmware reports this over
  Serial at 115200 baud.
