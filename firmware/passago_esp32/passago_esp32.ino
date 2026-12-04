// Uses NimBLE-Arduino (h2zero). Install it from Library Manager: search
// "NimBLE-Arduino" and install it (not "ESP32 BLE Arduino" / BLEDevice.h,
// and not the new arduino-esp32 core "BLE.h" library - this sketch does not
// use either of those).
#include <Arduino.h>
#include <NimBLEDevice.h>
#include <Preferences.h>
#include <LittleFS.h>
#include <Wire.h>
#include <esp_mac.h>
#include <Adafruit_GFX.h>
#include <Adafruit_SSD1306.h>
#include <string.h>
#include <strings.h>

// BLE backend: NimBLE-Arduino 2.6.0 (installed separately from ESP32 Core).
// Pinout is initially preserved exactly as in the prototype.
// Before final wiring, verify GPIO8/GPIO9 and GPIO4 against the exact
// ESP32-C3 board schematic and avoid boot-strapping/onboard-device pins.
static const int BUTTON_PIN = 4;
static const int OLED_SDA = 8;
static const int OLED_SCL = 9;

static const uint8_t PROTOCOL_VERSION = 1;
static const uint8_t MSG_EVENT = 0x01;
static const uint8_t MSG_SHIFT_SYNC = 0x02;
static const uint8_t MSG_ACK = 0x03;
static const uint8_t MSG_STATUS = 0x04;
static const uint8_t ACK_RESULT_DISCARD = 0x02;
static const uint8_t MSG_REASSIGN_PENDING = 0x05;
static const uint8_t MSG_DISCARD_PENDING = 0x06;
static const uint8_t MSG_TRIP_END = 0x07;
static const uint8_t MSG_TRIP_SYNC = 0x08;
static const uint8_t MSG_SHIFT_PROGRESS = 0x09;

static const BLEUUID SERVICE_UUID("7b2e0001-6d3a-4f8c-9a21-5c8d7e4b1000");
static const BLEUUID STATUS_UUID("7b2e0002-6d3a-4f8c-9a21-5c8d7e4b1000");
static const BLEUUID EVENTS_UUID("7b2e0003-6d3a-4f8c-9a21-5c8d7e4b1000");
static const BLEUUID COMMANDS_UUID("7b2e0004-6d3a-4f8c-9a21-5c8d7e4b1000");

static const size_t EVENT_PACKET_SIZE = 18;
static const size_t QUEUE_RECORD_SIZE = 20;
static const size_t QUEUE_CAPACITY = 200;
static const uint32_t MAGIC = 0x5047414F;
static const uint32_t HOLD_ARM_DELAY_MS = 1000;
static const uint32_t HOLD_PROGRESS_MS = 2000;
static const uint32_t HOLD_TO_END_TRIP_MS =
    HOLD_ARM_DELAY_MS + HOLD_PROGRESS_MS;
static const uint32_t TRIP_END_RETRY_MS = 2000;

struct PendingEvent {
  uint32_t deviceId;
  uint32_t sequence;
  uint64_t shiftId;
};

Preferences preferences;
Adafruit_SSD1306 display(128, 64, &Wire, -1);
BLECharacteristic *statusCharacteristic = nullptr;
BLECharacteristic *eventsCharacteristic = nullptr;
BLECharacteristic *commandsCharacteristic = nullptr;
BLEServer *server = nullptr;
bool displayAvailable = false;

uint32_t deviceId = 0;
uint32_t nextSequence = 1;
uint64_t synchronizedShiftId = 0;
bool activeShift = false;
bool tripActive = false;
uint32_t synchronizedPassengers = 0;
uint32_t synchronizedQuota = 0;
bool pendingTripEnd = false;
PendingEvent pendingTripEndEvent = {};
volatile bool connected = false;
volatile bool statusSubscribed = false;
volatile bool eventsSubscribed = false;
volatile bool statusSubscriptionPending = false;
volatile bool eventsSubscriptionPending = false;
volatile bool shiftSyncReceived = false;
volatile int disconnectReason = 0;
bool lastAckDisplayed = false;
bool lastAckWasTripEnd = false;
portMUX_TYPE callbackMux = portMUX_INITIALIZER_UNLOCKED;
volatile bool connectedEventPending = false;
volatile bool disconnectedEventPending = false;
static const uint8_t COMMAND_QUEUE_CAPACITY = 8;
uint8_t pendingCommands[COMMAND_QUEUE_CAPACITY][11];
uint8_t commandHead = 0;
uint8_t commandTail = 0;
uint8_t commandCount = 0;
volatile bool commandOverflow = false;
PendingEvent queue[QUEUE_CAPACITY];
size_t queueCount = 0;
char displayTitle[24] = "BOOTING";
char displayDetail[24] = "";
uint32_t lastDisplayFrameMs = 0;
char serialLine[24];
size_t serialLineLength = 0;
bool serialLineOverflow = false;
bool clearQueueConfirmationPending = false;
bool lastButtonLevel = HIGH;
bool buttonPressPending = false;
bool buttonPressStartedOnTrip = false;
bool buttonPressLongTriggered = false;
bool buttonReleaseTiming = false;
uint32_t buttonPressedAtMs = 0;
uint32_t buttonReleasedAtMs = 0;
uint32_t lastDebounceMs = 0;
uint32_t lastTripEndNotifyMs = 0;
uint32_t lastRetransmitMs = 0;

void putUint32(uint8_t *out, size_t offset, uint32_t value) {
  out[offset] = value & 0xff;
  out[offset + 1] = (value >> 8) & 0xff;
  out[offset + 2] = (value >> 16) & 0xff;
  out[offset + 3] = (value >> 24) & 0xff;
}

uint32_t getUint32(const uint8_t *in, size_t offset) {
  return uint32_t(in[offset]) |
         (uint32_t(in[offset + 1]) << 8) |
         (uint32_t(in[offset + 2]) << 16) |
         (uint32_t(in[offset + 3]) << 24);
}

void putUint64(uint8_t *out, size_t offset, uint64_t value) {
  for (int i = 0; i < 8; ++i) out[offset + i] = (value >> (8 * i)) & 0xff;
}

uint64_t getUint64(const uint8_t *in, size_t offset) {
  uint64_t value = 0;
  for (int i = 0; i < 8; ++i) value |= uint64_t(in[offset + i]) << (8 * i);
  return value;
}

void putUint16(uint8_t *out, size_t offset, uint16_t value) {
  out[offset] = value & 0xff;
  out[offset + 1] = (value >> 8) & 0xff;
}

bool loadQueue();
bool appendQueueRecord(const PendingEvent &event);
bool rewriteQueueWithout(size_t index);
bool rewriteQueueForShift(uint64_t shiftId);
bool clearPendingQueue();
bool commitQueueTempFile();
bool clearPendingTripEnd();
bool storePendingTripEnd();
void notifyTripEnd();
bool appendPassengerPress();

void drawCenteredText(const char *text, int y, uint8_t size) {
  display.setTextSize(size);
  const int width = strlen(text) * 6 * size;
  const int x = (128 - width) / 2;
  display.setCursor(x < 0 ? 0 : x, y);
  display.print(text);
}

void renderDisplay() {
  if (!displayAvailable) return;

  display.clearDisplay();
  display.setTextColor(SSD1306_WHITE);
  display.setTextSize(1);
  display.setCursor(4, 2);
  display.print("PASSAGO");
  display.setCursor(78, 2);
  display.print(connected ? "APP LINK" : "APP OFF");
  display.drawLine(0, 12, 127, 12, SSD1306_WHITE);

  drawCenteredText(displayTitle, 15, 1);
  if (displayDetail[0] != '\0') {
    drawCenteredText(displayDetail, 25, 1);
  } else if (strcmp(displayTitle, "TRIP END PENDING") == 0) {
    drawCenteredText("WAITING FOR APP", 25, 1);
  } else if (strcmp(displayTitle, "TRIP ENDED") == 0) {
    drawCenteredText("APP CONFIRMED", 25, 1);
  } else if (strcmp(displayTitle, "REGISTERED") == 0) {
    // Keep passenger confirmation clear of trip-hold instructions.
  } else if (buttonPressPending && buttonPressStartedOnTrip &&
             !buttonPressLongTriggered) {
    const uint32_t elapsed = millis() - buttonPressedAtMs;
    drawCenteredText(elapsed < HOLD_ARM_DELAY_MS ? "HOLD 1S TO START"
                                                 : "RELEASE TO CANCEL",
                     25, 1);
  } else if (tripActive) {
    drawCenteredText("HOLD 1S, THEN 2S", 25, 1);
  } else if (activeShift) {
    drawCenteredText("HOLD TO END DURING TRIP", 25, 1);
  } else {
    drawCenteredText("WAIT FOR APP SHIFT", 25, 1);
  }

  if (buttonPressPending && buttonPressStartedOnTrip &&
      !buttonPressLongTriggered &&
      millis() - buttonPressedAtMs >= HOLD_ARM_DELAY_MS) {
    const uint32_t elapsed = millis() - buttonPressedAtMs;
    const uint32_t progressElapsed = elapsed - HOLD_ARM_DELAY_MS;
    const uint32_t bounded = progressElapsed > HOLD_PROGRESS_MS
                                 ? HOLD_PROGRESS_MS
                                 : progressElapsed;
    const int progress = (bounded * 92) / HOLD_PROGRESS_MS;
    display.drawRect(16, 36, 96, 10, SSD1306_WHITE);
    if (progress > 0) display.fillRect(18, 38, progress, 6, SSD1306_WHITE);
  }

  display.drawLine(0, 52, 127, 52, SSD1306_WHITE);
  display.setTextSize(1);
  display.setCursor(4, 55);
  display.print("PAX");
  display.setCursor(25, 55);
  display.printf("%lu/%lu", (unsigned long)synchronizedPassengers,
                 (unsigned long)synchronizedQuota);
  display.setCursor(75, 55);
  display.print("PEND");
  display.setCursor(103, 55);
  display.printf("%03u", (unsigned)queueCount);
  display.display();
  lastDisplayFrameMs = millis();
}

void drawState(const char *line1, const char *line2 = nullptr) {
  if (!displayAvailable) return;
  snprintf(displayTitle, sizeof(displayTitle), "%s", line1);
  snprintf(displayDetail, sizeof(displayDetail), "%s", line2 ? line2 : "");
  renderDisplay();
}

void drawCurrentState() {
  if (pendingTripEnd) {
    if (!connected) {
      drawState("WAITING FOR APP", "TRIP END SAVED");
    } else {
      drawState("TRIP END PENDING",
                queueCount > 0 ? "QUEUE FIRST" : nullptr);
    }
  } else if (lastAckDisplayed) {
    drawState(lastAckWasTripEnd ? "TRIP ENDED" : "REGISTERED");
  } else if (queueCount > 0) {
    if (!connected) {
      drawState("WAITING FOR APP");
    } else if (!activeShift || synchronizedShiftId == 0) {
      drawState("WAITING FOR SHIFT");
    } else if (queue[0].shiftId != synchronizedShiftId) {
      drawState("SHIFT MISMATCH");
    } else {
      drawState("SENDING");
    }
  } else if (tripActive) {
    drawState("TRIP ACTIVE");
  } else {
    drawState(activeShift ? "READY" : "NO ACTIVE SHIFT");
  }
}

void updateHoldProgress() {
  if (!displayAvailable || !buttonPressPending || !buttonPressStartedOnTrip ||
      buttonPressLongTriggered ||
      millis() - buttonPressedAtMs < HOLD_ARM_DELAY_MS ||
      millis() - lastDisplayFrameMs < 50) {
    return;
  }
  renderDisplay();
}

void publishStatus() {
  uint8_t packet[5] = {PROTOCOL_VERSION, MSG_STATUS, 255, 0, 0};
  putUint16(packet, 3, (uint16_t)queueCount);
  if (statusCharacteristic == nullptr) return;
  statusCharacteristic->setValue(packet, sizeof(packet));
  if (statusSubscribed) statusCharacteristic->notify();
}

void notifyEvent(const PendingEvent &event) {
  if (eventsCharacteristic == nullptr || !eventsSubscribed) return;
  uint8_t packet[EVENT_PACKET_SIZE];
  packet[0] = PROTOCOL_VERSION;
  packet[1] = MSG_EVENT;
  putUint32(packet, 2, event.deviceId);
  putUint32(packet, 6, event.sequence);
  putUint64(packet, 10, event.shiftId);
  eventsCharacteristic->setValue(packet, sizeof(packet));
  if (!eventsCharacteristic->notify()) {
    Serial.printf("BLE notification failed for event %lu\n",
                  (unsigned long)event.sequence);
  } else {
    Serial.printf("Sent event %lu; waiting for app ACK\n",
                  (unsigned long)event.sequence);
  }
}

void notifyTripEnd() {
  if (eventsCharacteristic == nullptr || !connected || !eventsSubscribed ||
      !shiftSyncReceived || !pendingTripEnd || queueCount > 0) {
    return;
  }
  uint8_t packet[EVENT_PACKET_SIZE];
  packet[0] = PROTOCOL_VERSION;
  packet[1] = MSG_TRIP_END;
  putUint32(packet, 2, pendingTripEndEvent.deviceId);
  putUint32(packet, 6, pendingTripEndEvent.sequence);
  putUint64(packet, 10, pendingTripEndEvent.shiftId);
  eventsCharacteristic->setValue(packet, sizeof(packet));
  if (!eventsCharacteristic->notify()) {
    Serial.printf("Trip-end notification failed for event %lu\n",
                  (unsigned long)pendingTripEndEvent.sequence);
  } else {
    Serial.printf("Sent trip-end request %lu; waiting for app state sync\n",
                  (unsigned long)pendingTripEndEvent.sequence);
  }
  lastTripEndNotifyMs = millis();
}

bool clearPendingTripEnd() {
  if (preferences.isKey("trip_end_pend") &&
      !preferences.remove("trip_end_pend")) {
    return false;
  }
  preferences.remove("trip_end_seq");
  preferences.remove("trip_end_shift");
  pendingTripEnd = false;
  pendingTripEndEvent = {};
  return true;
}

bool storePendingTripEnd() {
  if (pendingTripEnd) return true;
  if (!activeShift || synchronizedShiftId == 0) return false;

  PendingEvent event;
  event.deviceId = deviceId;
  event.sequence = nextSequence;
  event.shiftId = synchronizedShiftId;
  uint32_t next = nextSequence + 1;
  if (next == 0) next = 1;

  if (preferences.putUInt("next_sequence", next) != sizeof(next)) {
    Serial.println("Could not save next event sequence");
    return false;
  }
  nextSequence = next;
  if (preferences.putUInt("trip_end_seq", event.sequence) !=
          sizeof(event.sequence) ||
      preferences.putULong64("trip_end_shift", event.shiftId) !=
          sizeof(event.shiftId)) {
    Serial.println("Could not save trip-end event details");
    preferences.remove("trip_end_seq");
    preferences.remove("trip_end_shift");
    return false;
  }
  if (preferences.putBool("trip_end_pend", true) == 0) {
    Serial.println("Could not save trip-end pending flag");
    preferences.remove("trip_end_seq");
    preferences.remove("trip_end_shift");
    return false;
  }

  pendingTripEndEvent = event;
  pendingTripEnd = true;
  Serial.printf("Stored trip-end request %lu\n",
                (unsigned long)event.sequence);
  return true;
}

bool appendPassengerPress() {
  if (!activeShift || synchronizedShiftId == 0) {
    Serial.println("Button press ignored: no active synchronized shift");
    drawState("NO ACTIVE SHIFT");
    return false;
  }
  PendingEvent event;
  event.deviceId = deviceId;
  event.sequence = nextSequence;
  event.shiftId = synchronizedShiftId;
  if (!appendQueueRecord(event)) {
    drawState("STORAGE ERROR", "QUEUE FULL");
    publishStatus();
    return false;
  }
  Serial.printf("Stored event %lu; pending=%u\n",
                (unsigned long)event.sequence, (unsigned)queueCount);
  nextSequence++;
  if (nextSequence == 0) nextSequence = 1;
  preferences.putUInt("next_sequence", nextSequence);
  drawCurrentState();
  publishStatus();
  if (connected && eventsSubscribed && queueCount > 0) {
    notifyEvent(queue[0]);
    lastRetransmitMs = millis();
  }
  return true;
}

bool loadQueue() {
  queueCount = 0;
  if (!LittleFS.exists("/queue.bin") && LittleFS.exists("/queue.bak")) {
    if (!LittleFS.rename("/queue.bak", "/queue.bin")) return false;
  } else if (LittleFS.exists("/queue.bin") && LittleFS.exists("/queue.bak")) {
    LittleFS.remove("/queue.bak");
  }
  if (!LittleFS.exists("/queue.bin")) return true;
  File file = LittleFS.open("/queue.bin", "r");
  if (!file) return false;
  uint8_t record[QUEUE_RECORD_SIZE];
  while (file.available() >= (int)QUEUE_RECORD_SIZE) {
    if (file.read(record, sizeof(record)) != sizeof(record)) break;
    uint32_t magic = getUint32(record, 0);
    if (magic != MAGIC) continue;
    if (queueCount >= QUEUE_CAPACITY) break;
    PendingEvent event;
    event.deviceId = getUint32(record, 4);
    event.sequence = getUint32(record, 8);
    event.shiftId = getUint64(record, 12);
    queue[queueCount++] = event;
  }
  file.close();
  return true;
}

bool commitQueueTempFile() {
  const bool hadQueue = LittleFS.exists("/queue.bin");
  if (hadQueue) {
    if (LittleFS.exists("/queue.bak") && !LittleFS.remove("/queue.bak")) {
      return false;
    }
    if (!LittleFS.rename("/queue.bin", "/queue.bak")) return false;
  }
  if (!LittleFS.rename("/queue.tmp", "/queue.bin")) {
    if (hadQueue && !LittleFS.rename("/queue.bak", "/queue.bin")) {
      Serial.println("Failed to restore durable queue backup");
    }
    return false;
  }
  if (hadQueue) LittleFS.remove("/queue.bak");
  return true;
}

bool appendQueueRecord(const PendingEvent &event) {
  if (queueCount >= QUEUE_CAPACITY) return false;
  File file = LittleFS.open("/queue.bin", "a");
  if (!file) return false;
  uint8_t record[QUEUE_RECORD_SIZE];
  putUint32(record, 0, MAGIC);
  putUint32(record, 4, event.deviceId);
  putUint32(record, 8, event.sequence);
  putUint64(record, 12, event.shiftId);
  bool ok = file.write(record, sizeof(record)) == sizeof(record);
  file.flush();
  file.close();
  if (!ok) return false;
  queue[queueCount++] = event;
  return true;
}

bool rewriteQueueWithout(size_t index) {
  if (index >= queueCount) return false;
  if (LittleFS.exists("/queue.tmp")) LittleFS.remove("/queue.tmp");
  File file = LittleFS.open("/queue.tmp", "w");
  if (!file) return false;
  bool ok = true;
  for (size_t i = 0; i < queueCount; ++i) {
    if (i == index) continue;
    uint8_t record[QUEUE_RECORD_SIZE];
    putUint32(record, 0, MAGIC);
    putUint32(record, 4, queue[i].deviceId);
    putUint32(record, 8, queue[i].sequence);
    putUint64(record, 12, queue[i].shiftId);
    if (file.write(record, sizeof(record)) != sizeof(record)) {
      ok = false;
      break;
    }
  }
  file.flush();
  file.close();
  if (!ok) {
    LittleFS.remove("/queue.tmp");
    return false;
  }
  if (!commitQueueTempFile()) {
    LittleFS.remove("/queue.tmp");
    return false;
  }
  for (size_t i = index; i + 1 < queueCount; ++i) queue[i] = queue[i + 1];
  queueCount--;
  return true;
}

bool rewriteQueueForShift(uint64_t shiftId) {
  if (shiftId == 0) return false;
  if (LittleFS.exists("/queue.tmp")) LittleFS.remove("/queue.tmp");
  File file = LittleFS.open("/queue.tmp", "w");
  if (!file) return false;
  bool ok = true;
  for (size_t i = 0; i < queueCount; ++i) {
    uint8_t record[QUEUE_RECORD_SIZE];
    putUint32(record, 0, MAGIC);
    putUint32(record, 4, queue[i].deviceId);
    putUint32(record, 8, queue[i].sequence);
    putUint64(record, 12, shiftId);
    if (file.write(record, sizeof(record)) != sizeof(record)) {
      ok = false;
      break;
    }
  }
  file.flush();
  file.close();
  if (!ok) {
    LittleFS.remove("/queue.tmp");
    return false;
  }
  if (!commitQueueTempFile()) {
    LittleFS.remove("/queue.tmp");
    return false;
  }
  for (size_t i = 0; i < queueCount; ++i) queue[i].shiftId = shiftId;
  return true;
}

bool clearPendingQueue() {
  if (!clearPendingTripEnd()) return false;
  if (LittleFS.exists("/queue.bin") && !LittleFS.remove("/queue.bin")) {
    return false;
  }
  if (LittleFS.exists("/queue.bak") && !LittleFS.remove("/queue.bak")) {
    return false;
  }
  if (LittleFS.exists("/queue.tmp") && !LittleFS.remove("/queue.tmp")) {
    return false;
  }
  queueCount = 0;
  return true;
}

class ServerCallbacks : public BLEServerCallbacks {
  void onConnect(BLEServer *bleServer, BLEConnInfo &conn) override {
    portENTER_CRITICAL(&callbackMux);
    connected = true;
    shiftSyncReceived = false;
    connectedEventPending = true;
    portEXIT_CRITICAL(&callbackMux);
  }

  void onDisconnect(BLEServer *bleServer, BLEConnInfo &conn, int reason) override {
    portENTER_CRITICAL(&callbackMux);
    connected = false;
    statusSubscribed = false;
    eventsSubscribed = false;
    shiftSyncReceived = false;
    disconnectReason = reason;
    disconnectedEventPending = true;
    portEXIT_CRITICAL(&callbackMux);
  }
};

class StatusCallbacks : public BLECharacteristicCallbacks {
  void onSubscribe(BLECharacteristic *characteristic, BLEConnInfo &conn,
                   uint16_t value) override {
    portENTER_CRITICAL(&callbackMux);
    statusSubscribed = (value & 1) != 0;
    statusSubscriptionPending = statusSubscribed;
    portEXIT_CRITICAL(&callbackMux);
  }
};

class EventCallbacks : public BLECharacteristicCallbacks {
  void onSubscribe(BLECharacteristic *characteristic, BLEConnInfo &conn,
                   uint16_t value) override {
    portENTER_CRITICAL(&callbackMux);
    eventsSubscribed = (value & 1) != 0;
    eventsSubscriptionPending = eventsSubscribed;
    portEXIT_CRITICAL(&callbackMux);
  }
};

class CommandCallbacks : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic *characteristic, BLEConnInfo &conn) override {
    const std::string value = characteristic->getValue();
    if (value.size() != 11 || (uint8_t)value[0] != PROTOCOL_VERSION) return;
    if ((uint8_t)value[1] != MSG_SHIFT_SYNC &&
        (uint8_t)value[1] != MSG_ACK &&
        (uint8_t)value[1] != MSG_REASSIGN_PENDING &&
        (uint8_t)value[1] != MSG_DISCARD_PENDING &&
        (uint8_t)value[1] != MSG_TRIP_SYNC &&
        (uint8_t)value[1] != MSG_SHIFT_PROGRESS) {
      return;
    }

    portENTER_CRITICAL(&callbackMux);
    if (commandCount == COMMAND_QUEUE_CAPACITY) {
      commandOverflow = true;
    } else {
      memcpy(pendingCommands[commandTail], value.data(), value.size());
      commandTail = (commandTail + 1) % COMMAND_QUEUE_CAPACITY;
      commandCount++;
    }
    portEXIT_CRITICAL(&callbackMux);
  }
};

ServerCallbacks serverCallbacks;
StatusCallbacks statusCallbacks;
EventCallbacks eventCallbacks;
CommandCallbacks commandCallbacks;

void processSerialInput() {
  while (Serial.available() > 0) {
    const char character = (char)Serial.read();
    if (character == '\r') continue;
    if (character != '\n') {
      if (serialLineLength + 1 < sizeof(serialLine)) {
        serialLine[serialLineLength++] = character;
      } else {
        serialLineOverflow = true;
      }
      continue;
    }

    serialLine[serialLineLength] = '\0';
    serialLineLength = 0;
    if (serialLineOverflow) {
      Serial.println("Serial command too long; ignored");
      serialLineOverflow = false;
      continue;
    }

    if (clearQueueConfirmationPending) {
      clearQueueConfirmationPending = false;
      if (strcasecmp(serialLine, "YES") != 0) {
        Serial.println("Queue reset cancelled");
        continue;
      }
      if (LittleFS.exists("/queue.bin") && !LittleFS.remove("/queue.bin")) {
        Serial.println("Failed to remove /queue.bin; queue was not cleared");
        drawState("STORAGE ERROR");
        continue;
      }
      queueCount = 0;
      Serial.println("Pax queue cleared");
      drawCurrentState();
      publishStatus();
    } else if (strcasecmp(serialLine, "CLEAR PAX") == 0) {
      clearQueueConfirmationPending = true;
      Serial.println("This removes all pending passenger events. Send YES to confirm.");
    }
  }
}

void setup() {
  Serial.begin(115200);
  pinMode(BUTTON_PIN, INPUT_PULLUP);
  Wire.begin(OLED_SDA, OLED_SCL);
  Wire.beginTransmission(0x3C);
  const bool oledResponding = Wire.endTransmission() == 0;
  displayAvailable =
      oledResponding && display.begin(SSD1306_SWITCHCAPVCC, 0x3C);
  if (!displayAvailable) {
    Serial.println("OLED not responding at 0x3C; continuing without display");
  } else {
    Serial.printf("OLED ready at 0x3C (SDA GPIO%d, SCL GPIO%d)\n",
                  OLED_SDA, OLED_SCL);
    display.setTextSize(1);
    display.setTextColor(SSD1306_WHITE);
    drawState("READY");
  }

  if (!LittleFS.begin(true)) drawState("STORAGE ERROR");

  preferences.begin("passago", false);
  if (!preferences.isKey("device_id")) {
    uint8_t mac[6];
    esp_read_mac(mac, ESP_MAC_WIFI_STA);
    deviceId = uint32_t(mac[2]) << 24 | uint32_t(mac[3]) << 16 |
                uint32_t(mac[4]) << 8 | uint32_t(mac[5]);
    if (deviceId == 0) deviceId = 0x50474147;
    preferences.putUInt("device_id", deviceId);
  } else {
    deviceId = preferences.getUInt("device_id");
  }
  nextSequence = preferences.getUInt("next_sequence", 1);
  synchronizedShiftId = preferences.getULong64("shift_id", 0);
  activeShift = preferences.getBool("shift_active", false);
  tripActive = preferences.getBool("trip_active", false) && activeShift &&
               synchronizedShiftId != 0;
  lastButtonLevel = digitalRead(BUTTON_PIN) == LOW ? LOW : HIGH;
  pendingTripEnd = preferences.getBool("trip_end_pend", false);
  if (pendingTripEnd) {
    pendingTripEndEvent.deviceId = deviceId;
    pendingTripEndEvent.sequence =
        preferences.getUInt("trip_end_seq", 0);
    pendingTripEndEvent.shiftId = preferences.getULong64("trip_end_shift", 0);
    if (pendingTripEndEvent.sequence == 0 ||
        pendingTripEndEvent.shiftId == 0) {
      Serial.println("Stored trip-end request is invalid; removing it");
      if (!clearPendingTripEnd()) {
        Serial.println("Failed to remove invalid stored trip-end request");
      }
    } else {
      Serial.printf("Trip-end request pending: event %lu\n",
                    (unsigned long)pendingTripEndEvent.sequence);
    }
  }
  Serial.printf("Button GPIO%d initial level: %s\n", BUTTON_PIN,
                digitalRead(BUTTON_PIN) == HIGH ? "HIGH" : "LOW");
  Serial.printf("Saved shift state: active=%u, shift=%llu\n",
                activeShift ? 1 : 0,
                (unsigned long long)synchronizedShiftId);

  loadQueue();
  if (queueCount > 0) {
    Serial.printf("Pax pending: %u. Send CLEAR PAX, then YES, to reset the queue.\n",
                  (unsigned)queueCount);
  }
  if (queueCount >= QUEUE_CAPACITY) drawState("STORAGE ERROR", "QUEUE FULL");

  if (!BLEDevice::init("PassaGo button")) {
    Serial.println("BLE initialization failed");
    drawState("BLE ERROR");
    while (true) delay(1000);
  }
  server = BLEDevice::createServer();
  if (server == nullptr) {
    Serial.println("NimBLE server creation failed");
    drawState("BLE ERROR");
    while (true) delay(1000);
  }
  server->setCallbacks(&serverCallbacks);

  BLEService *service = server->createService(SERVICE_UUID);
  if (service == nullptr) {
    Serial.println("NimBLE service creation failed");
    drawState("BLE ERROR");
    while (true) delay(1000);
  }
  statusCharacteristic = service->createCharacteristic(
    STATUS_UUID, NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY);
  eventsCharacteristic = service->createCharacteristic(
    EVENTS_UUID, NIMBLE_PROPERTY::NOTIFY);
  commandsCharacteristic = service->createCharacteristic(
    COMMANDS_UUID, NIMBLE_PROPERTY::WRITE);
  if (statusCharacteristic == nullptr || eventsCharacteristic == nullptr ||
      commandsCharacteristic == nullptr) {
    Serial.println("NimBLE characteristic creation failed");
    drawState("BLE ERROR");
    while (true) delay(1000);
  }
  statusCharacteristic->setCallbacks(&statusCallbacks);
  eventsCharacteristic->setCallbacks(&eventCallbacks);
  commandsCharacteristic->setCallbacks(&commandCallbacks);

  if (!service->start() || !server->start()) {
    Serial.println("NimBLE GATT server start failed");
    drawState("BLE ERROR");
    while (true) delay(1000);
  }

  BLEAdvertising *advertising = BLEDevice::getAdvertising();
  BLEAdvertisementData advertisingData;
  advertisingData.setFlags(0x06);
  advertisingData.setName("PassaGo button");
  advertising->setAdvertisementData(advertisingData);
  BLEAdvertisementData scanResponseData;
  scanResponseData.addServiceUUID(SERVICE_UUID);
  advertising->setScanResponseData(scanResponseData);
  if (!advertising->start()) {
    Serial.println("BLE advertising start failed");
    drawState("BLE ERROR");
    while (true) delay(1000);
  }
  Serial.println("PassaGo BLE GATT server ready and advertising");
  Serial.printf("BLE device name: PassaGo button; service UUID: %s\n",
                SERVICE_UUID.toString().c_str());

  publishStatus();
  drawCurrentState();
}

void loop() {
  static uint32_t registeredUntilMs = 0;

  processSerialInput();

  bool wasConnected = false;
  bool wasDisconnected = false;
  bool replayEvents = false;
  bool sendStatus = false;
  bool queueCommand = false;
  bool overflowed = false;
  int clientDisconnectReason = 0;
  uint8_t command[11];
  portENTER_CRITICAL(&callbackMux);
  wasConnected = connectedEventPending;
  wasDisconnected = disconnectedEventPending;
  replayEvents = eventsSubscriptionPending;
  sendStatus = statusSubscriptionPending;
  connectedEventPending = false;
  disconnectedEventPending = false;
  eventsSubscriptionPending = false;
  statusSubscriptionPending = false;
  if (commandCount > 0) {
    memcpy(command, pendingCommands[commandHead], sizeof(command));
    commandHead = (commandHead + 1) % COMMAND_QUEUE_CAPACITY;
    commandCount--;
    queueCommand = true;
  }
  overflowed = commandOverflow;
  commandOverflow = false;
  clientDisconnectReason = disconnectReason;
  disconnectReason = 0;
  portEXIT_CRITICAL(&callbackMux);

  if (wasDisconnected) {
    Serial.printf("BLE client disconnected (reason %d); restarting advertising\n",
                  clientDisconnectReason);
    if (server != nullptr && !server->startAdvertising()) {
      Serial.println("BLE advertising restart failed");
    }
    drawCurrentState();
  }
  if (wasConnected) {
    Serial.println("BLE client connected");
    drawCurrentState();
    publishStatus();
  }
  if (sendStatus) publishStatus();
  if (overflowed) Serial.println("BLE command queue full; command was not accepted");
  if (replayEvents && eventsSubscribed) {
    Serial.printf("BLE event notifications enabled; replaying %u pending event(s)\n",
                  (unsigned)queueCount);
    if (queueCount > 0) notifyEvent(queue[0]);
    else if (pendingTripEnd) notifyTripEnd();
    lastRetransmitMs = millis();
  }

  if (queueCommand) {
    if (command[1] == MSG_SHIFT_SYNC && command[2] <= 1) {
      const uint64_t previousShiftId = synchronizedShiftId;
      activeShift = command[2] == 1;
      synchronizedShiftId = getUint64(command, 3);
      shiftSyncReceived = true;
      preferences.putBool("shift_active", activeShift);
      preferences.putULong64("shift_id", synchronizedShiftId);
      if (!activeShift || synchronizedShiftId != previousShiftId) {
        tripActive = false;
        preferences.putBool("trip_active", false);
      }
      if (pendingTripEnd &&
          (!activeShift ||
           synchronizedShiftId != pendingTripEndEvent.shiftId)) {
        if (!clearPendingTripEnd()) {
          Serial.println("Failed to clear stale trip-end request");
        }
      }
      drawCurrentState();
      publishStatus();
    } else if (command[1] == MSG_TRIP_SYNC && command[2] <= 1) {
      tripActive = command[2] == 1 && activeShift &&
                   synchronizedShiftId != 0;
      preferences.putBool("trip_active", tripActive);
      if (!tripActive && pendingTripEnd) {
        if (clearPendingTripEnd()) {
          Serial.println("Trip-end request acknowledged by app state sync");
          lastAckDisplayed = true;
          lastAckWasTripEnd = true;
          registeredUntilMs = millis() + 1500;
          drawState("TRIP ENDED");
        } else {
          Serial.println("Failed to clear acknowledged trip-end request");
          drawState("STORAGE ERROR");
        }
      } else {
        drawCurrentState();
      }
      publishStatus();
      if (pendingTripEnd) notifyTripEnd();
    } else if (command[1] == MSG_SHIFT_PROGRESS) {
      synchronizedPassengers = getUint32(command, 2);
      synchronizedQuota = getUint32(command, 6);
      drawCurrentState();
    } else if (command[1] == MSG_ACK) {
      uint32_t ackDevice = getUint32(command, 2);
      uint32_t ackSequence = getUint32(command, 6);
      uint8_t result = command[10];
      Serial.printf("ACK received: device %lu, event %lu, result %u\n",
                    (unsigned long)ackDevice, (unsigned long)ackSequence,
                    (unsigned)result);
      if (ackDevice == deviceId) {
        bool matchedHead = false;
        for (size_t i = 0; i < queueCount; ++i) {
          if (i == 0 && queue[i].sequence == ackSequence &&
              (result == 0x00 || result == 0x01 ||
               result == ACK_RESULT_DISCARD)) {
            matchedHead = true;
            if (rewriteQueueWithout(i)) {
              if (result == ACK_RESULT_DISCARD) {
                Serial.printf("Discarded pending event %lu by app request\n",
                              (unsigned long)ackSequence);
                lastAckDisplayed = false;
                lastAckWasTripEnd = false;
                registeredUntilMs = 0;
              } else {
                lastAckDisplayed = !buttonPressPending;
                lastAckWasTripEnd = false;
                registeredUntilMs =
                    lastAckDisplayed ? millis() + 1500 : 0;
              }
              drawCurrentState();
              publishStatus();
              if (queueCount > 0 && eventsSubscribed) {
                notifyEvent(queue[0]);
                lastRetransmitMs = millis();
              } else if (pendingTripEnd) {
                notifyTripEnd();
              }
            } else {
              Serial.println("Failed to remove acknowledged event from durable queue");
              drawState("STORAGE ERROR");
            }
            break;
          }
        }
        if (!matchedHead) {
          Serial.printf("ACK did not match queue head (pending %u)\n",
                        (unsigned)queueCount);
        }
      } else {
        Serial.println("ACK device ID did not match this handlebar button");
      }
    } else if (command[1] == MSG_REASSIGN_PENDING) {
      const uint64_t shiftId = getUint64(command, 2);
      const size_t reassignedCount = queueCount;
      if (rewriteQueueForShift(shiftId)) {
        Serial.printf("Reassigned %u pending press(es) to shift %llu\n",
                      (unsigned)reassignedCount,
                      (unsigned long long)shiftId);
        drawCurrentState();
        publishStatus();
        if (queueCount > 0 && eventsSubscribed) {
          notifyEvent(queue[0]);
          lastRetransmitMs = millis();
        } else if (pendingTripEnd) {
          notifyTripEnd();
        }
      } else {
        Serial.println("Failed to reassign pending presses in durable queue");
        drawState("STORAGE ERROR");
      }
    } else if (command[1] == MSG_DISCARD_PENDING) {
      const size_t discardedCount = queueCount;
      if (clearPendingQueue()) {
        Serial.printf("Discarded all %u pending press(es) from device queue\n",
                      (unsigned)discardedCount);
        drawCurrentState();
        publishStatus();
        if (pendingTripEnd) notifyTripEnd();
      } else {
        Serial.println("Failed to clear durable pending queue");
        drawState("STORAGE ERROR");
      }
    }
  }

  const bool buttonLevel = digitalRead(BUTTON_PIN) == LOW ? LOW : HIGH;
  uint32_t now = millis();
  if (buttonPressPending) {
    if (buttonLevel == HIGH && !buttonReleaseTiming) {
      buttonReleaseTiming = true;
      buttonReleasedAtMs = now;
    } else if (buttonLevel == LOW) {
      buttonReleaseTiming = false;
    }
  }
  if (buttonPressPending && buttonPressStartedOnTrip &&
      buttonLevel == LOW && !buttonPressLongTriggered &&
      now - buttonPressedAtMs >= HOLD_TO_END_TRIP_MS) {
    buttonPressLongTriggered = true;
    if (storePendingTripEnd()) {
      drawCurrentState();
      notifyTripEnd();
    } else {
      Serial.println("Could not save trip-end request");
      drawState("STORAGE ERROR", "TRIP END");
    }
  }

  if (buttonLevel != lastButtonLevel && now - lastDebounceMs >= 50) {
    lastDebounceMs = now;
    lastButtonLevel = buttonLevel;
    if (buttonLevel == LOW) {
      lastAckDisplayed = false;
      lastAckWasTripEnd = false;
      registeredUntilMs = 0;
      buttonPressPending = true;
      buttonPressStartedOnTrip = tripActive;
      buttonPressLongTriggered = false;
      buttonReleaseTiming = false;
      buttonPressedAtMs = now;
      Serial.printf("Button pressed; activeShift=%u, tripActive=%u\n",
                    activeShift ? 1 : 0, tripActive ? 1 : 0);
      if (buttonPressStartedOnTrip) drawCurrentState();
    } else if (buttonPressPending) {
      const uint32_t releasedAt =
          buttonReleaseTiming ? buttonReleasedAtMs : now;
      const uint32_t pressDuration = releasedAt - buttonPressedAtMs;
      buttonPressPending = false;
      if (buttonPressLongTriggered ||
          (buttonPressStartedOnTrip &&
           pressDuration >= HOLD_TO_END_TRIP_MS)) {
        if (!buttonPressLongTriggered) {
          buttonPressLongTriggered = true;
          if (storePendingTripEnd()) {
            notifyTripEnd();
          } else {
            Serial.println("Could not save trip-end request");
            drawState("STORAGE ERROR", "TRIP END");
          }
        }
        Serial.printf("Trip-end hold released after %lu ms\n",
                      (unsigned long)pressDuration);
      } else {
        Serial.printf("Short press released after %lu ms\n",
                      (unsigned long)pressDuration);
        appendPassengerPress();
      }
      buttonPressStartedOnTrip = false;
      buttonPressLongTriggered = false;
      buttonReleaseTiming = false;
      drawCurrentState();
    }
  }

  if (connected && eventsSubscribed && queueCount > 0 &&
      now - lastRetransmitMs >= 2000) {
    lastRetransmitMs = now;
    notifyEvent(queue[0]);
  }
  if (pendingTripEnd && queueCount == 0 && connected && eventsSubscribed &&
      now - lastTripEndNotifyMs >= TRIP_END_RETRY_MS) {
    notifyTripEnd();
  }

  if (lastAckDisplayed && (int32_t)(now - registeredUntilMs) >= 0) {
    lastAckDisplayed = false;
    lastAckWasTripEnd = false;
    registeredUntilMs = 0;
    drawCurrentState();
  }
  updateHoldProgress();
  delay(5);
}
