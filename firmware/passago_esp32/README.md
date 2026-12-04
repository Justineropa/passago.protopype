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

Button presses are stored durably on the device. When the app subscribes after
connecting or reconnecting, the firmware sends the oldest pending event and
waits for its app acknowledgment before sending the next one. An unacknowledged
event is retried every two seconds, so a disconnect does not discard it; after
an acknowledgment, the next queued event is sent immediately.
The app's confirmed discard action sends a distinct acknowledgment for only
the current queue head; it is removed without being counted, and later events
remain durable until individually handled.
For a shift mismatch, the app also offers a single confirmed action to assign
all currently queued presses to the active shift, or to discard the entire
queue. Reassignment rewrites the durable queue before replay resumes.

During an app-synchronized trip, a short button press registers a passenger
when released. For trip end, hold the button for one second to show the OLED
progress bar, then continue holding for two seconds to store a trip-end request.
The request retries over BLE until the app reports the trip ended. It survives
reconnects and device restarts; it is cleared if the app ends the trip itself
or synchronizes a different shift.

## OLED status

The 128x64 display uses a steady status layout with the app link, current
shift/event state, served-passengers/quota count, and pending queue count
visible together. The hold progress bar appears only after the button has been
held for one second during an active trip, then fills over the next two seconds.
After a passenger press is acknowledged, the display briefly shows
`REGISTERED`; ordinary presses do not show a hold bar.
If queued events cannot be counted because no shift is active or the event
belongs to another shift, the OLED now shows that state instead of claiming it
is sending. The app dashboard shows the queued and active shift IDs and offers a
confirmed bulk action to add all saved presses to the active shift or discard
all of them. The choice is confirmed once for the whole queue.
During a trip the OLED shows the hold-to-end instruction and updates progress
only during the final two seconds of the three-second hold. It also shows
pending and completed trip-end states. The app syncs passenger and quota counts
to the device and explains the physical button gesture on the trip screen.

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
  Serial at 115200 baud. At boot it checks for an I2C response at `0x3C` and
  reports the initial GPIO4 level. Button press/release durations and stored
  event counts are logged to help distinguish a wiring/input problem from an
  app or BLE problem.
