#include <Arduino.h>
#include <NimBLEDevice.h>
#include <Preferences.h>
#include <LittleFS.h>
#include <Wire.h>
#include <esp_mac.h>
#include <Adafruit_GFX.h>
#include <Adafruit_SSD1306.h>
#include <string.h>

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

static const char *SERVICE_UUID = "7b2e0001-6d3a-4f8c-9a21-5c8d7e4b1000";
static const char *STATUS_UUID = "7b2e0002-6d3a-4f8c-9a21-5c8d7e4b1000";
static const char *EVENTS_UUID = "7b2e0003-6d3a-4f8c-9a21-5c8d7e4b1000";
static const char *COMMANDS_UUID = "7b2e0004-6d3a-4f8c-9a21-5c8d7e4b1000";

static const size_t EVENT_PACKET_SIZE = 18;
static const size_t QUEUE_RECORD_SIZE = 20;
static const size_t QUEUE_CAPACITY = 200;
static const uint32_t MAGIC = 0x5047414F;

struct PendingEvent {
  uint32_t deviceId;
  uint32_t sequence;
  uint64_t shiftId;
};

Preferences preferences;
Adafruit_SSD1306 display(128, 64, &Wire, -1);
NimBLECharacteristic *statusCharacteristic = nullptr;
NimBLECharacteristic *eventsCharacteristic = nullptr;
NimBLECharacteristic *commandsCharacteristic = nullptr;
NimBLEServer *server = nullptr;
volatile bool statusSubscribed = false;
volatile bool eventsSubscribed = false;
volatile bool eventsSubscriptionPending = false;
bool displayAvailable = false;

uint32_t deviceId = 0;
uint32_t nextSequence = 1;
uint64_t synchronizedShiftId = 0;
bool activeShift = false;
volatile bool connected = false;
bool lastAckDisplayed = false;
uint32_t lastRegisteredSequence = 0;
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
static const uint32_t DISPLAY_FRAME_INTERVAL_MS = 300;
char displayTitle[24] = "BOOTING";
char displayDetail[24] = "";
uint32_t lastDisplayFrameMs = 0;
uint8_t displayAnimationFrame = 0;
char serialLine[24];
size_t serialLineLength = 0;
bool serialLineOverflow = false;
bool clearQueueConfirmationPending = false;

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

bool loadQueue();
bool appendQueueRecord(const PendingEvent &event);
bool rewriteQueueWithout(size_t index);
void putUint16(uint8_t *out, size_t offset, uint16_t value);

void drawCenteredText(const char *text, int y, uint8_t size) {
  display.setTextSize(size);
  const int width = strlen(text) * 6 * size;
  const int x = (128 - width) / 2;
  display.setCursor(x < 0 ? 0 : x, y);
  display.print(text);
}

void drawProgressDots(int y) {
  for (uint8_t i = 0; i < 3; ++i) {
    const int x = 56 + i * 8;
    if (i == displayAnimationFrame) display.fillCircle(x, y, 2, SSD1306_WHITE);
    else display.drawCircle(x, y, 2, SSD1306_WHITE);
  }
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

  if (strcmp(displayTitle, "READY") == 0) {
    drawCenteredText("READY", 23, 2);
    drawProgressDots(43);
  } else if (strcmp(displayTitle, "NO ACTIVE SHIFT") == 0) {
    drawCenteredText("NO ACTIVE", 18, 2);
    drawCenteredText("SHIFT", 35, 2);
  } else if (strcmp(displayTitle, "WAITING FOR APP") == 0) {
    drawCenteredText("WAITING FOR APP", 24, 1);
    drawProgressDots(42);
  } else if (strcmp(displayTitle, "SENDING") == 0) {
    drawCenteredText("SENDING", 23, 2);
    drawProgressDots(43);
  } else if (strcmp(displayTitle, "REGISTERED!") == 0) {
    drawCenteredText("REGISTERED", 19, 1);
    display.drawCircle(64, 39, 9, SSD1306_WHITE);
    display.drawLine(59, 39, 63, 43, SSD1306_WHITE);
    display.drawLine(63, 43, 70, 34, SSD1306_WHITE);
  } else if (strcmp(displayTitle, "STORAGE ERROR") == 0) {
    if (displayDetail[0] != '\0') {
      drawCenteredText("STORAGE ERROR", 23, 1);
      drawCenteredText(displayDetail, 37, 1);
    } else {
      drawCenteredText("STORAGE", 17, 2);
      drawCenteredText("ERROR", 34, 2);
    }
  } else if (strcmp(displayTitle, "BLE ERROR") == 0) {
    drawCenteredText("BLE ERROR", 25, 2);
  } else {
    const uint8_t size = strlen(displayTitle) <= 10 ? 2 : 1;
    drawCenteredText(displayTitle, 24, size);
    if (displayDetail[0] != '\0') drawCenteredText(displayDetail, 40, 1);
  }

  display.drawLine(0, 52, 127, 52, SSD1306_WHITE);
  display.setTextSize(1);
  display.setCursor(4, 55);
  display.print("PAX PENDING");
  display.setCursor(100, 55);
  display.printf("%03u", (unsigned)queueCount);
  display.display();
  lastDisplayFrameMs = millis();
}

void drawState(const char *line1, const char *line2 = nullptr) {
  if (!displayAvailable) return;
  snprintf(displayTitle, sizeof(displayTitle), "%s", line1);
  snprintf(displayDetail, sizeof(displayDetail), "%s", line2 ? line2 : "");
  displayAnimationFrame = 0;
  renderDisplay();
}

void drawCurrentState() {
  if (queueCount > 0) {
    drawState(connected ? "SENDING" : "WAITING FOR APP");
  } else {
    drawState(activeShift ? "READY" : "NO ACTIVE SHIFT");
  }
}

void updateDisplayAnimation() {
  const bool animated =
      strcmp(displayTitle, "READY") == 0 ||
      strcmp(displayTitle, "WAITING FOR APP") == 0 ||
      strcmp(displayTitle, "SENDING") == 0 ||
      strcmp(displayTitle, "REGISTERED!") == 0;
  if (!displayAvailable || !animated ||
      millis() - lastDisplayFrameMs < DISPLAY_FRAME_INTERVAL_MS) {
    return;
  }
  displayAnimationFrame = (displayAnimationFrame + 1) % 3;
  renderDisplay();
}

void publishStatus() {
  uint8_t packet[5] = {PROTOCOL_VERSION, MSG_STATUS, 255, 0, 0};
  putUint16(packet, 3, (uint16_t)queueCount);
  statusCharacteristic->setValue(packet, sizeof(packet));
  if (statusSubscribed) statusCharacteristic->notify();
}

void putUint16(uint8_t *out, size_t offset, uint16_t value) {
  out[offset] = value & 0xff;
  out[offset + 1] = (value >> 8) & 0xff;
}

void notifyEvent(const PendingEvent &event) {
  uint8_t packet[EVENT_PACKET_SIZE];
  packet[0] = PROTOCOL_VERSION;
  packet[1] = MSG_EVENT;
  putUint32(packet, 2, event.deviceId);
  putUint32(packet, 6, event.sequence);
  putUint64(packet, 10, event.shiftId);
  eventsCharacteristic->setValue(packet, sizeof(packet));
  if (eventsSubscribed) {
    eventsCharacteristic->notify();
  }
}

bool loadQueue() {
  queueCount = 0;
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
  if (LittleFS.exists("/queue.bin")) LittleFS.remove("/queue.bin");
  if (!LittleFS.rename("/queue.tmp", "/queue.bin")) return false;
  for (size_t i = index; i + 1 < queueCount; ++i) queue[i] = queue[i + 1];
  queueCount--;
  return true;
}

void clearPendingQueue() {
  if (connected) {
    Serial.println("Queue reset cancelled: disconnect the app first.");
    return;
  }
  if (LittleFS.exists("/queue.bin") && !LittleFS.remove("/queue.bin")) {
    Serial.println("Queue reset failed: could not remove /queue.bin.");
    drawState("STORAGE ERROR", "CLEAR FAILED");
    return;
  }
  queueCount = 0;
  lastAckDisplayed = false;
  Serial.println("Pending passenger queue cleared; device settings preserved.");
  publishStatus();
  drawCurrentState();
}

void processSerialInput() {
  while (Serial.available() > 0) {
    const int value = Serial.read();
    if (value < 0) return;
    const char character = (char)value;
    if (character == '\r' || character == '\n') {
      if (serialLineLength == 0 && !serialLineOverflow) continue;
      serialLine[serialLineLength] = '\0';
      if (serialLineOverflow) {
        Serial.println("Serial command too long.");
      } else if (clearQueueConfirmationPending) {
        clearQueueConfirmationPending = false;
        if (strcmp(serialLine, "YES") == 0) clearPendingQueue();
        else Serial.println("Queue reset cancelled.");
      } else if (strcmp(serialLine, "CLEAR PAX") == 0) {
        if (connected) {
          Serial.println("Disconnect the app before resetting the queue.");
        } else {
          clearQueueConfirmationPending = true;
          Serial.printf("Clear %u pending passenger event(s)? Type YES to confirm.\n",
                        (unsigned)queueCount);
        }
      } else {
        Serial.println("Unknown command. Type CLEAR PAX to reset the queue.");
      }
      serialLineLength = 0;
      serialLineOverflow = false;
      continue;
    }
    if (!serialLineOverflow) {
      if (serialLineLength < sizeof(serialLine) - 1) {
        serialLine[serialLineLength++] = character;
      } else {
        serialLineOverflow = true;
      }
    }
  }
}

class PassaGoServerCallbacks : public NimBLEServerCallbacks {
  void onConnect(NimBLEServer *bleServer, NimBLEConnInfo &connInfo) override {
    portENTER_CRITICAL(&callbackMux);
    connected = true;
    connectedEventPending = true;
    portEXIT_CRITICAL(&callbackMux);
  }

  void onDisconnect(NimBLEServer *bleServer, NimBLEConnInfo &connInfo,
                    int reason) override {
    portENTER_CRITICAL(&callbackMux);
    connected = false;
    disconnectedEventPending = true;
    statusSubscribed = false;
    eventsSubscribed = false;
    eventsSubscriptionPending = false;
    portEXIT_CRITICAL(&callbackMux);
  }
};

class PassaGoSubscriptionCallbacks : public NimBLECharacteristicCallbacks {
 public:
  explicit PassaGoSubscriptionCallbacks(
      volatile bool *subscribed, volatile bool *replayPending = nullptr)
      : subscribed_(subscribed), replayPending_(replayPending) {}

 private:
  volatile bool *subscribed_;
  volatile bool *replayPending_;

  void onSubscribe(NimBLECharacteristic *characteristic,
                   NimBLEConnInfo &connInfo, uint16_t subValue) override {
    portENTER_CRITICAL(&callbackMux);
    *subscribed_ = (subValue & 0x01) != 0;
    if (*subscribed_ && replayPending_) *replayPending_ = true;
    portEXIT_CRITICAL(&callbackMux);
  }
};

class PassaGoCommandCallbacks : public NimBLECharacteristicCallbacks {
  void onWrite(NimBLECharacteristic *characteristic,
               NimBLEConnInfo &connInfo) override {
    const NimBLEAttValue &value = characteristic->getValue();
    if (value.size() != 11 || value.data()[0] != PROTOCOL_VERSION) return;
    if (value.data()[1] != MSG_SHIFT_SYNC && value.data()[1] != MSG_ACK) return;

    portENTER_CRITICAL(&callbackMux);
    if (commandCount == COMMAND_QUEUE_CAPACITY) {
      commandOverflow = true;
    } else {
      memcpy(pendingCommands[commandTail], value.data(), 11);
      commandTail = (commandTail + 1) % COMMAND_QUEUE_CAPACITY;
      commandCount++;
    }
    portEXIT_CRITICAL(&callbackMux);
  }
};

PassaGoServerCallbacks serverCallbacks;
PassaGoSubscriptionCallbacks statusSubscriptionCallbacks(&statusSubscribed);
PassaGoSubscriptionCallbacks eventsSubscriptionCallbacks(
    &eventsSubscribed, &eventsSubscriptionPending);
PassaGoCommandCallbacks commandCallbacks;

void setup() {
  Serial.begin(115200);
  pinMode(BUTTON_PIN, INPUT_PULLUP);
  Wire.begin(OLED_SDA, OLED_SCL);
  displayAvailable = display.begin(SSD1306_SWITCHCAPVCC, 0x3C);
  if (!displayAvailable) {
    Serial.println("OLED not found at 0x3C; continuing without display");
  } else {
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

  loadQueue();
  if (queueCount > 0) {
    Serial.printf("Pax pending: %u. Send CLEAR PAX, then YES, to reset the queue.\n",
                  (unsigned)queueCount);
  }
  if (queueCount >= QUEUE_CAPACITY) drawState("STORAGE ERROR", "QUEUE FULL");

  if (!NimBLEDevice::init("PassaGo button")) {
    Serial.println("NimBLE initialization failed");
    drawState("BLE ERROR");
    while (true) delay(1000);
  }
  server = NimBLEDevice::createServer();
  if (!server) {
    Serial.println("NimBLE server creation failed");
    drawState("BLE ERROR");
    while (true) delay(1000);
  }
  server->setCallbacks(&serverCallbacks);
  server->advertiseOnDisconnect(false);

  NimBLEService *service = server->createService(SERVICE_UUID);
  if (!service) {
    Serial.println("NimBLE service creation failed");
    drawState("BLE ERROR");
    while (true) delay(1000);
  }
  statusCharacteristic = service->createCharacteristic(
      STATUS_UUID, NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY, 5);
  eventsCharacteristic = service->createCharacteristic(
      EVENTS_UUID, NIMBLE_PROPERTY::NOTIFY, EVENT_PACKET_SIZE);
  commandsCharacteristic = service->createCharacteristic(
      COMMANDS_UUID, NIMBLE_PROPERTY::WRITE, 11);
  if (!statusCharacteristic || !eventsCharacteristic || !commandsCharacteristic) {
    Serial.println("NimBLE characteristic creation failed");
    drawState("BLE ERROR");
    while (true) delay(1000);
  }
  statusCharacteristic->setCallbacks(&statusSubscriptionCallbacks);
  eventsCharacteristic->setCallbacks(&eventsSubscriptionCallbacks);
  commandsCharacteristic->setCallbacks(&commandCallbacks);

  if (!server->start()) {
    Serial.println("NimBLE GATT server start failed");
    drawState("BLE ERROR");
    while (true) delay(1000);
  }

  NimBLEAdvertising *advertising = NimBLEDevice::getAdvertising();
  if (!advertising ||
      !advertising->setName("PassaGo button") ||
      !advertising->addServiceUUID(SERVICE_UUID)) {
    Serial.println("NimBLE advertising configuration failed");
    drawState("BLE ERROR");
    while (true) delay(1000);
  }
  advertising->enableScanResponse(true);
  if (!advertising->start()) {
    Serial.println("NimBLE advertising start failed");
    drawState("BLE ERROR");
    while (true) delay(1000);
  }
  Serial.println("PassaGo NimBLE GATT server ready and advertising");
  Serial.printf("BLE device name: PassaGo button; service UUID: %s\n", SERVICE_UUID);

  publishStatus();
  drawCurrentState();
}

void loop() {
  static bool lastButton = HIGH;
  static uint32_t lastDebounceMs = 0;
  static uint32_t lastRetransmitMs = 0;
  static uint32_t registeredUntilMs = 0;

  processSerialInput();

  bool wasConnected = false;
  bool wasDisconnected = false;
  bool replayEvents = false;
  bool queueCommand = false;
  bool overflowed = false;
  uint8_t command[11];
  portENTER_CRITICAL(&callbackMux);
  wasConnected = connectedEventPending;
  wasDisconnected = disconnectedEventPending;
  replayEvents = eventsSubscriptionPending;
  connectedEventPending = false;
  disconnectedEventPending = false;
  eventsSubscriptionPending = false;
  if (commandCount > 0) {
    memcpy(command, pendingCommands[commandHead], sizeof(command));
    commandHead = (commandHead + 1) % COMMAND_QUEUE_CAPACITY;
    commandCount--;
    queueCommand = true;
  }
  overflowed = commandOverflow;
  commandOverflow = false;
  portEXIT_CRITICAL(&callbackMux);

  if (wasDisconnected) {
    Serial.println("BLE client disconnected; restarting advertising");
    NimBLEAdvertising *advertising = NimBLEDevice::getAdvertising();
    if (!advertising || !advertising->start()) {
      Serial.println("NimBLE advertising restart failed");
    }
    drawCurrentState();
  }
  if (wasConnected) {
    Serial.println("BLE client connected");
    drawCurrentState();
    if (queueCount > 0) {
      for (size_t i = 0; i < queueCount; ++i) notifyEvent(queue[i]);
    }
    publishStatus();
  }
  if (overflowed) Serial.println("BLE command queue full; command was not accepted");
  if (replayEvents && eventsSubscribed) {
    Serial.printf("BLE event notifications enabled; replaying %u pending event(s)\n",
                  (unsigned)queueCount);
    for (size_t i = 0; i < queueCount; ++i) notifyEvent(queue[i]);
    lastRetransmitMs = millis();
  }

  if (queueCommand) {
    if (command[1] == MSG_SHIFT_SYNC && command[2] <= 1) {
      activeShift = command[2] == 1;
      synchronizedShiftId = getUint64(command, 3);
      preferences.putBool("shift_active", activeShift);
      preferences.putULong64("shift_id", synchronizedShiftId);
      drawCurrentState();
      publishStatus();
    } else if (command[1] == MSG_ACK) {
      uint32_t ackDevice = getUint32(command, 2);
      uint32_t ackSequence = getUint32(command, 6);
      uint8_t result = command[10];
      if (ackDevice == deviceId) {
        for (size_t i = 0; i < queueCount; ++i) {
          if (queue[i].sequence == ackSequence &&
              (result == 0x00 || result == 0x01)) {
            if (rewriteQueueWithout(i)) {
              lastAckDisplayed = true;
              registeredUntilMs = millis() + 1500;
              lastRegisteredSequence = ackSequence;
              drawState("REGISTERED!");
              publishStatus();
            } else {
              Serial.println("Failed to remove acknowledged event from durable queue");
              drawState("STORAGE ERROR");
            }
            break;
          }
        }
      }
    }
  }

  bool button = digitalRead(BUTTON_PIN);
  uint32_t now = millis();
  bool pressedEdge = lastButton == HIGH && button == LOW;
  lastButton = button;
  if (pressedEdge && now - lastDebounceMs >= 50) {
    lastDebounceMs = now;
    if (!activeShift || synchronizedShiftId == 0) {
      drawState("NO ACTIVE SHIFT");
      delay(30);
      return;
    }
    PendingEvent event;
    event.deviceId = deviceId;
    event.sequence = nextSequence;
    event.shiftId = synchronizedShiftId;
    if (!appendQueueRecord(event)) {
      drawState("STORAGE ERROR", "QUEUE FULL");
      publishStatus();
      return;
    }
    nextSequence++;
    if (nextSequence == 0) nextSequence = 1;
    preferences.putUInt("next_sequence", nextSequence);
    drawState(connected ? "SENDING" : "WAITING FOR APP");
    publishStatus();
    if (connected) {
      notifyEvent(event);
      lastRetransmitMs = now;
    }
  }

  if (connected && queueCount > 0 && now - lastRetransmitMs >= 2000) {
    lastRetransmitMs = now;
    notifyEvent(queue[0]);
  }

  if (lastAckDisplayed && (int32_t)(now - registeredUntilMs) >= 0) {
    lastAckDisplayed = false;
    registeredUntilMs = 0;
    drawCurrentState();
  }
  updateDisplayAnimation();
  delay(5);
}
