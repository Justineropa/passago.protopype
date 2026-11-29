#include <Arduino.h>
#include <BLE.h>
#include <Preferences.h>
#include <LittleFS.h>
#include <Wire.h>
#include <esp_mac.h>
#include <Adafruit_GFX.h>
#include <Adafruit_SSD1306.h>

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

static const BLEUUID SERVICE_UUID("7b2e0001-6d3a-4f8c-9a21-5c8d7e4b1000");
static const BLEUUID STATUS_UUID("7b2e0002-6d3a-4f8c-9a21-5c8d7e4b1000");
static const BLEUUID EVENTS_UUID("7b2e0003-6d3a-4f8c-9a21-5c8d7e4b1000");
static const BLEUUID COMMANDS_UUID("7b2e0004-6d3a-4f8c-9a21-5c8d7e4b1000");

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
BLECharacteristic statusCharacteristic;
BLECharacteristic eventsCharacteristic;
BLECharacteristic commandsCharacteristic;
BLEServer server;

uint32_t deviceId = 0;
uint32_t nextSequence = 1;
uint64_t synchronizedShiftId = 0;
bool activeShift = false;
bool connected = false;
bool lastAckDisplayed = false;
uint32_t lastRegisteredSequence = 0;
PendingEvent queue[QUEUE_CAPACITY];
size_t queueCount = 0;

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

void drawState(const char *line1, const char *line2 = nullptr) {
  display.clearDisplay();
  display.setTextColor(SSD1306_WHITE);
  display.setTextSize(1);
  display.setCursor(0, 0);
  display.println("PassaGo");
  display.drawLine(0, 10, 127, 10, SSD1306_WHITE);
  display.setTextSize(line2 ? 1 : 2);
  display.setCursor(0, 20);
  display.println(line1);
  if (line2) {
    display.setCursor(0, 36);
    display.println(line2);
  }
  display.setTextSize(1);
  display.setCursor(0, 54);
  display.printf("Pax pending: %u", (unsigned)queueCount);
  display.display();
}

void publishStatus() {
  uint8_t packet[5] = {PROTOCOL_VERSION, MSG_STATUS, 255, 0, 0};
  putUint16(packet, 3, (uint16_t)queueCount);
  statusCharacteristic.setValue(packet, sizeof(packet));
  if (statusCharacteristic.getSubscribedCount() > 0) statusCharacteristic.notify();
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
  eventsCharacteristic.setValue(packet, sizeof(packet));
  if (eventsCharacteristic.getSubscribedCount() > 0) {
    eventsCharacteristic.notify();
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

void onClientConnect(BLEServer bleServer, const BLEConnInfo &conn) {
  connected = true;
  drawState(activeShift ? "READY" : "NO ACTIVE SHIFT");
  if (queueCount > 0) {
    for (size_t i = 0; i < queueCount; ++i) notifyEvent(queue[i]);
  }
  publishStatus();
}

void onClientDisconnect(BLEServer bleServer, const BLEConnInfo &conn, uint8_t reason) {
  connected = false;
  bleServer.startAdvertising();
  drawState(queueCount > 0 ? "WAITING FOR APP" : "READY");
}

void setup() {
  Serial.begin(115200);
  pinMode(BUTTON_PIN, INPUT_PULLUP);
  Wire.begin(OLED_SDA, OLED_SCL);
  if (!display.begin(SSD1306_SWITCHCAPVCC, 0x3C)) {
    for (;;) delay(1000);
  }
  display.setTextSize(1);
  display.setTextColor(SSD1306_WHITE);
  drawState("READY");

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
  if (queueCount >= QUEUE_CAPACITY) drawState("STORAGE ERROR", "QUEUE FULL");

  BTStatus initStatus = BLE.begin("PassaGo button");
  if (!initStatus) drawState("BLE ERROR");
  server = BLE.createServer();
  server.onConnect(onClientConnect);
  server.onDisconnect(onClientDisconnect);

  BLEService service = server.createService(SERVICE_UUID);
  statusCharacteristic = service.createCharacteristic(
    STATUS_UUID, BLEProperty::Read | BLEProperty::Notify, BLEPermission::ReadOpen);
  eventsCharacteristic = service.createCharacteristic(
    EVENTS_UUID, BLEProperty::Notify, BLEPermission::ReadOpen);
  commandsCharacteristic = service.createCharacteristic(
    COMMANDS_UUID, BLEProperty::Write, BLEPermission::WriteOpen);

  commandsCharacteristic.onWrite([](BLECharacteristic characteristic, const BLEConnInfo &conn) {
    size_t valueLength = 0;
    const uint8_t *value = characteristic.getValue(&valueLength);
    if (valueLength == 11 && value[0] == PROTOCOL_VERSION) {
      if (value[1] == MSG_SHIFT_SYNC) {
        if (value[2] > 1) return;
        activeShift = value[2] == 1;
        synchronizedShiftId = getUint64(value, 3);
        if (!activeShift) synchronizedShiftId = getUint64(value, 3);
        preferences.putBool("shift_active", activeShift);
        preferences.putULong64("shift_id", synchronizedShiftId);
        drawState(activeShift ? "READY" : "NO ACTIVE SHIFT");
        publishStatus();
      } else if (value[1] == MSG_ACK) {
        uint32_t ackDevice = getUint32(value, 2);
        uint32_t ackSequence = getUint32(value, 6);
        uint8_t result = value[10];
        if (ackDevice != deviceId) return;
        for (size_t i = 0; i < queueCount; ++i) {
          if (queue[i].sequence == ackSequence &&
              (result == 0x00 || result == 0x01)) {
            rewriteQueueWithout(i);
            lastAckDisplayed = true;
            lastRegisteredSequence = ackSequence;
            drawState("REGISTERED!");
            publishStatus();
            break;
          }
        }
      }
    }
  });

  server.start();
  BLEAdvertising advertising = BLE.getAdvertising();
  advertising.addServiceUUID(SERVICE_UUID);
  advertising.start();

  publishStatus();
  if (!activeShift) drawState("NO ACTIVE SHIFT");
  else if (queueCount > 0) drawState("WAITING FOR APP");
  else drawState("READY");
}

void loop() {
  static bool lastButton = HIGH;
  static uint32_t lastDebounceMs = 0;
  static uint32_t lastRetransmitMs = 0;
  static uint32_t registeredUntilMs = 0;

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
  }

  if (connected && queueCount > 0 && now - lastRetransmitMs >= 2000) {
    lastRetransmitMs = now;
    notifyEvent(queue[0]);
  }

  if (lastAckDisplayed && now > registeredUntilMs) {
    registeredUntilMs = now + 1500;
  }
  if (lastAckDisplayed && now - lastDebounceMs > 1500) {
    lastAckDisplayed = false;
    drawState(queueCount > 0 ? "SENDING" : (activeShift ? "READY" : "NO ACTIVE SHIFT"));
  }
  delay(5);
}
