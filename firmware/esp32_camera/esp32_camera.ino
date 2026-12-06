#include <Arduino.h>
#include <Naedim.h>
#include <CaneDetail.h>
#include "CameraConfig.h"
#include <WiFi.h>
#include <WebServer.h>
#include <WebSocketsServer.h>
#include <esp_camera.h>
#include <esp_timer.h>
#include <esp_task_wdt.h>
#include <freertos/FreeRTOS.h>
#include <freertos/task.h>
#include <freertos/semphr.h>

cane::Controller cameraController(false);
cane::Uptime cameraUptime;
cane::SerialParser cameraUsbParser;
WebServer server(8080);
WebSocketsServer cameraSocket(80);
SemaphoreHandle_t controllerMutex = nullptr;
bool cameraReady = false, serverReady = false;
uint32_t frameSequence = 0, lastCapture = 0, captureErrors = 0;
uint32_t lastRateWindow = 0, framesThisWindow = 0;
uint8_t producedRate = 0;
bool haveCapture = false;
bool cameraWatchdogReady = false;
bool socketConnected = false;
uint8_t socketClient = 0;
uint32_t lastFrameSent = 0, lastSocketStatus = 0;
bool ackPending = false;
uint8_t pendingAck[3] = {0x11, 0, 0};
cane::DetailCapture detail;
bool detailRefused = false;
uint8_t refusedDetailId = 0;
constexpr framesize_t kStreamSize = FRAMESIZE_QVGA, kDetailSize = FRAMESIZE_SVGA;
uint32_t cameraMs() { return static_cast<uint32_t>(esp_timer_get_time() / 1000); }
void publishDetail();

bool lockController() { return xSemaphoreTake(controllerMutex, pdMS_TO_TICKS(10)) == pdTRUE; }
void unlockController() { xSemaphoreGive(controllerMutex); }
void cameraWriteMotors(cane::Motors m) {
  ledcWrite(kCameraMotorLeftPin, m.left);
  ledcWrite(kCameraMotorCenterPin, m.center);
  ledcWrite(kCameraMotorRightPin, m.right);
}
void hapticTask(void*) {
  bool watchdog = esp_task_wdt_add(nullptr) == ESP_OK;
  TickType_t wake = xTaskGetTickCount();
  for (;;) {
    cane::Motors motors;
    if (lockController()) {
      motors = cameraController.step(millis());
      unlockController();
    }
    cameraWriteMotors(motors);
    if (watchdog) esp_task_wdt_reset();
    vTaskDelayUntil(&wake, pdMS_TO_TICKS(5));
  }
}
bool authorize() {
  const String expected = String("Bearer ") + kCameraApiToken;
  const String supplied = server.header("Authorization");
  bool match = supplied.length() == expected.length();
  uint8_t difference = 0;
  if (match)
    for (size_t i = 0; i < expected.length(); ++i) difference |= expected[i] ^ supplied[i];
  if (!match || difference) {
    server.send(401, "text/plain", "Unauthorized");
    return false;
  }
  return true;
}
bool printableAscii(const char* text) {
  for (; *text; ++text) {
    const unsigned char c = static_cast<unsigned char>(*text);
    if (c < 0x20 || c > 0x7e) return false;
  }
  return true;
}
bool validJpeg(const camera_fb_t* frame) {
  return frame && frame->format == PIXFORMAT_JPEG && frame->len >= 4 && frame->len <= 128 * 1024 &&
         frame->buf[0] == 0xff && frame->buf[1] == 0xd8 && frame->buf[frame->len - 2] == 0xff &&
         frame->buf[frame->len - 1] == 0xd9;
}
void sendBinary(const uint8_t* data, size_t length) {
  server.sendHeader("Cache-Control", "no-store");
  server.setContentLength(length);
  server.send(200, "application/octet-stream", "");
  server.sendContent(reinterpret_cast<const char*>(data), length);
}
void handleHaptic() {
  if (!authorize()) return;
  String body = server.arg("plain");
  if (body.length() != 6 || server.header("Content-Type") != "application/octet-stream") {
    server.send(400, "text/plain", "Expected six binary command bytes");
    return;
  }
  if (!lockController()) {
    server.send(503, "text/plain", "Controller busy");
    return;
  }
  bool accepted =
      cameraController.onCommand(reinterpret_cast<const uint8_t*>(body.c_str()), 6, cane::Source::CameraHttp, millis());
  unlockController();
  server.send(accepted ? 204 : 409, "text/plain", "");
}
void handleStatus() {
  if (!authorize()) return;
  uint32_t now = millis();
  if (!lockController()) {
    server.send(503, "text/plain", "Controller busy");
    return;
  }
  cane::Status s =
      cameraController.status(now, cameraUptime.seconds(now), cane::kUnknownBattery, false,
                              kCameraDriverFaultPin >= 0 && digitalRead(kCameraDriverFaultPin) == HIGH, producedRate);
  unlockController();
  s.hapticSupervised = kCameraDriverFaultPin >= 0;
  s.sensorOk = cameraReady && haveCapture && cane::elapsed(now, lastCapture) < 700;
  uint8_t bytes[12];
  cane::encodeStatus(s, bytes);
  sendBinary(bytes, 12);
}
void handleCapture() {
  if (!authorize()) return;
  if (!cameraReady) {
    server.send(503, "text/plain", "Camera unavailable");
    return;
  }
  camera_fb_t* frame = esp_camera_fb_get();
  if (!frame) {
    ++captureErrors;
    server.send(503, "text/plain", "Capture failed");
    return;
  }
  int64_t stamp = static_cast<int64_t>(frame->timestamp.tv_sec) * 1000000 + frame->timestamp.tv_usec;
  int64_t age = (esp_timer_get_time() - stamp) / 1000;
  if (!validJpeg(frame) || age < 0 || age > 500) {
    esp_camera_fb_return(frame);
    ++captureErrors;
    server.send(503, "text/plain", "Stale or invalid frame");
    return;
  }
  lastCapture = millis();
  haveCapture = true;
  ++framesThisWindow;
  server.sendHeader("Cache-Control", "no-store");
  server.sendHeader("X-Frame-Seq", String(frameSequence++));
  server.sendHeader("X-Frame-Age-Ms", String(static_cast<uint32_t>(age)));
  server.sendHeader("X-Capture-Uptime-Ms", String(lastCapture - static_cast<uint32_t>(age)));
  server.sendHeader("X-Image-Width", String(frame->width));
  server.sendHeader("X-Image-Height", String(frame->height));
  server.setContentLength(frame->len);
  server.send(200, "image/jpeg", "");
  server.sendContent(reinterpret_cast<const char*>(frame->buf), frame->len);
  esp_camera_fb_return(frame);
}
void socketEvent(uint8_t client, WStype_t type, uint8_t* payload, size_t length) {
  if (type == WStype_CONNECTED) {
    if (socketConnected) {
      cameraSocket.disconnect(client);
      return;
    }
    socketClient = client;
    socketConnected = true;
    lastSocketStatus = millis() - 1000;
  } else if (client != socketClient)
    return;
  if (!lockController()) return;
  if (type == WStype_DISCONNECTED) {
    socketConnected = false;
    cameraController.disconnect(cane::Source::CameraHttp);
  } else if (type == WStype_BIN && length >= 1 && payload[0] == 0x10) {
    bool accepted = cameraController.onCommand(payload + 1, length - 1, cane::Source::CameraHttp, millis());
    cane::encodeAck(payload + 1, length - 1, accepted, pendingAck + 1);
    ackPending = true;
  } else if (type == WStype_BIN && length == 2 && payload[0] == 0x12) {
    if (!cameraReady || !detail.request(payload[1], cameraMs())) {
      detailRefused = true;
      refusedDetailId = payload[1];
    }
  }
  unlockController();
  if (ackPending) {
    ackPending = false;
    cameraSocket.sendBIN(socketClient, pendingAck, 3);
  }
}
void publishSocket(uint32_t now) {
  if (!socketConnected) return;
  // The phone waits for status before consuming frames. Send it before capture can block.
  if (cane::elapsed(now, lastSocketStatus) >= 1000 && lockController()) {
    lastSocketStatus = now;
    cane::Status s =
        cameraController.status(now, cameraUptime.seconds(now), cane::kUnknownBattery, false,
                                kCameraDriverFaultPin >= 0 && digitalRead(kCameraDriverFaultPin) == HIGH, producedRate);
    unlockController();
    s.hapticSupervised = kCameraDriverFaultPin >= 0;
    s.sensorOk = cameraReady && haveCapture && cane::elapsed(now, lastCapture) < 700;
    uint8_t message[13];
    message[0] = 2;
    cane::encodeStatus(s, message + 1);
    cameraSocket.sendBIN(socketClient, message, 13);
  }
  if (detailRefused) {
    detailRefused = false;
    const uint8_t answer[2] = {0x03, refusedDetailId};
    cameraSocket.sendBIN(socketClient, answer, 2);
  }
  if (cameraReady && detail.active()) {
    publishDetail();
    return;
  }
  now = millis();
  if (cameraReady && cane::elapsed(now, lastFrameSent) >= 200) {
    lastFrameSent = now;
    camera_fb_t* frame = esp_camera_fb_get();
    if (!frame) {
      ++captureErrors;
      return;
    }
    int64_t stamp = static_cast<int64_t>(frame->timestamp.tv_sec) * 1000000 + frame->timestamp.tv_usec;
    int64_t age = (esp_timer_get_time() - stamp) / 1000;
    if (validJpeg(frame) && age >= 0 && age <= 200) {
      uint8_t* message = static_cast<uint8_t*>(malloc(frame->len + 5));
      if (message) {
        message[0] = 1;
        cane::put16(message + 1, static_cast<uint16_t>(frameSequence++));
        // The phone adds local processing time to the board's capture age without comparing clocks.
        cane::put16(message + 3, static_cast<uint16_t>(age));
        memcpy(message + 5, frame->buf, frame->len);
        if (cameraSocket.sendBIN(socketClient, message, frame->len + 5)) {
          lastCapture = millis() - static_cast<uint32_t>(age);
          haveCapture = true;
          ++framesThisWindow;
        }
        free(message);
      } else
        ++captureErrors;
    } else
      ++captureErrors;
    esp_camera_fb_return(frame);
  }
}
void setFrameSize(framesize_t size) {
  sensor_t* sensor = esp_camera_sensor_get();
  if (!sensor || sensor->set_framesize(sensor, size)) ++captureErrors;
}
void publishDetail() {
  const cane::DetailCapture::Action action = detail.poll(cameraMs());
  if (action == cane::DetailCapture::Action::SwitchUp) {
    setFrameSize(kDetailSize);
    return;
  }
  if (action == cane::DetailCapture::Action::SwitchDown) {
    setFrameSize(kStreamSize);
    if (detail.failed()) {
      const uint8_t answer[2] = {0x03, detail.id()};
      cameraSocket.sendBIN(socketClient, answer, 2);
    }
    return;
  }
  if (!detail.active()) return;
  camera_fb_t* frame = esp_camera_fb_get();
  if (!frame) {
    ++captureErrors;
    return;
  }
  int64_t stamp = static_cast<int64_t>(frame->timestamp.tv_sec) * 1000000 + frame->timestamp.tv_usec;
  int64_t age = (esp_timer_get_time() - stamp) / 1000;
  const uint32_t capturedAt = static_cast<uint32_t>(stamp / 1000);
  if (validJpeg(frame) && age >= 0 && age <= 300 && detail.take(frame->width, capturedAt)) {
    uint8_t* message = static_cast<uint8_t*>(malloc(frame->len + 8));
    if (message) {
      message[0] = 3;
      message[1] = detail.id();
      cane::put16(message + 2, static_cast<uint16_t>(age));
      cane::put16(message + 4, frame->width);
      cane::put16(message + 6, frame->height);
      memcpy(message + 8, frame->buf, frame->len);
      cameraSocket.sendBIN(socketClient, message, frame->len + 8);
      free(message);
    } else
      ++captureErrors;
  }
  esp_camera_fb_return(frame);
}
bool initializeCamera() {
  camera_config_t config = {};
  // Reserve LEDC timer/channel 0 for XCLK. The haptic outputs use timers 1 and 2.
  config.ledc_channel = LEDC_CHANNEL_0;
  config.ledc_timer = LEDC_TIMER_0;
  config.pin_d0 = 5;
  config.pin_d1 = 18;
  config.pin_d2 = 19;
  config.pin_d3 = 21;
  config.pin_d4 = 36;
  config.pin_d5 = 39;
  config.pin_d6 = 34;
  config.pin_d7 = 35;
  config.pin_xclk = 0;
  config.pin_pclk = 22;
  config.pin_vsync = 25;
  config.pin_href = 23;
  config.pin_sccb_sda = 26;
  config.pin_sccb_scl = 27;
  config.pin_pwdn = 32;
  config.pin_reset = -1;
  config.xclk_freq_hz = 20000000;
  // Allocate camera buffers at detail size before switching to stream size.
  config.pixel_format = PIXFORMAT_JPEG;
  config.frame_size = kDetailSize;
  config.jpeg_quality = 12;
  config.fb_count = 2;
  config.fb_location = CAMERA_FB_IN_PSRAM;
  config.grab_mode = CAMERA_GRAB_LATEST;
  if (!psramFound() || esp_camera_init(&config) != ESP_OK) return false;
  sensor_t* sensor = esp_camera_sensor_get();
  if (!sensor || sensor->set_hmirror(sensor, kCameraMirror) || sensor->set_vflip(sensor, kCameraFlip) ||
      sensor->set_framesize(sensor, kStreamSize)) {
    esp_camera_deinit();
    return false;
  }
  return true;
}
void setup() {
  Serial.begin(115200);
  pinMode(kCameraMotorLeftPin, OUTPUT);
  pinMode(kCameraMotorCenterPin, OUTPUT);
  pinMode(kCameraMotorRightPin, OUTPUT);
  digitalWrite(kCameraMotorLeftPin, LOW);
  digitalWrite(kCameraMotorCenterPin, LOW);
  digitalWrite(kCameraMotorRightPin, LOW);
  if (kCameraDriverFaultPin >= 0) pinMode(kCameraDriverFaultPin, INPUT_PULLUP);
  controllerMutex = xSemaphoreCreateMutex();
  if (!controllerMutex) {
    Serial.println("Haptic mutex allocation failed");
    return;
  }
  bool pwm = ledcAttachChannel(kCameraMotorLeftPin, 1000, 8, 2) &&
             ledcAttachChannel(kCameraMotorCenterPin, 1000, 8, 3) &&
             ledcAttachChannel(kCameraMotorRightPin, 1000, 8, 4);
  if (!pwm) {
    Serial.println("Haptic PWM initialization failed");
    return;
  }
  cameraWriteMotors(cane::Motors{});
  cameraReady = initializeCamera();
  Serial.printf("Camera: %s; PSRAM: %u bytes\n", cameraReady ? "ready" : "unavailable", ESP.getPsramSize());
  esp_task_wdt_config_t watchdog = {};
  watchdog.timeout_ms = 5000;
  watchdog.idle_core_mask = 0;
  watchdog.trigger_panic = true;
  esp_err_t result = esp_task_wdt_init(&watchdog);
  if (result == ESP_ERR_INVALID_STATE) result = esp_task_wdt_reconfigure(&watchdog);
  cameraWatchdogReady = result == ESP_OK;
  if (cameraWatchdogReady && esp_task_wdt_status(nullptr) != ESP_OK)
    cameraWatchdogReady = esp_task_wdt_add(nullptr) == ESP_OK;
  if (xTaskCreatePinnedToCore(hapticTask, "cane-haptics", 4096, nullptr, 2, nullptr, 1) != pdPASS) {
    Serial.println("Haptic task creation failed");
    return;
  }
  if (strlen(kCameraPassword) < 12 || strlen(kCameraPassword) > 63 || !printableAscii(kCameraPassword) ||
      strlen(kCameraApiToken) < 32 || strncmp(kCameraPassword, "replace-", 8) == 0 ||
      strncmp(kCameraApiToken, "replace-", 8) == 0) {
    Serial.println("Set CameraConfig.local.h credentials before enabling Wi-Fi");
    return;
  }
  WiFi.persistent(false);
  WiFi.mode(WIFI_AP);
  WiFi.softAPdisconnect(false);
  if (!WiFi.softAP(kCameraSsid, kCameraPassword, 6, false, 1)) {
    Serial.println("Wi-Fi AP initialization failed");
    return;
  }
  const char* headers[] = {"Authorization", "Content-Type"};
  server.collectHeaders(headers, 2);
  server.on("/capture", HTTP_GET, handleCapture);
  server.on("/status", HTTP_GET, handleStatus);
  server.on("/haptic", HTTP_POST, handleHaptic);
  server.onNotFound([]() { server.send(404, "text/plain", "Not found"); });
  server.begin();
  serverReady = true;
  cameraSocket.begin();
  cameraSocket.onEvent(socketEvent);
  cameraSocket.enableHeartbeat(1000, 3000, 2);
  Serial.print("Cane camera AP address: ");
  Serial.println(WiFi.softAPIP());
}
void loop() {
  uint32_t now = millis();
  cameraUptime.seconds(now);
  if (serverReady) {
    cameraSocket.loop();
    server.handleClient();
    publishSocket(millis());
  }
  if (controllerMutex)
    for (uint8_t i = 0; i < 64 && Serial.available(); ++i) {
      if (!cameraUsbParser.add(static_cast<uint8_t>(Serial.read()), now)) continue;
      if (!lockController()) continue;
      if (cameraUsbParser.type() == cane::Message::Haptic) {
        bool ok =
            cameraController.onCommand(cameraUsbParser.body(), cameraUsbParser.length(), cane::Source::Usb, millis());
        unlockController();
        uint8_t ack[2], frame[26];
        cane::encodeAck(cameraUsbParser.body(), cameraUsbParser.length(), ok, ack);
        size_t n = cane::encodeSerial(cane::Message::Ack, ack, 2, frame);
        if (Serial.availableForWrite() >= static_cast<int>(n)) Serial.write(frame, n);
      } else
        unlockController();
    }
  now = millis();
  if (cane::elapsed(now, lastRateWindow) >= 1000) {
    uint32_t rate = framesThisWindow * 1000 / cane::elapsed(now, lastRateWindow);
    producedRate = rate > 255 ? 255 : rate;
    framesThisWindow = 0;
    lastRateWindow = now;
  }
  if (cameraWatchdogReady) esp_task_wdt_reset();
  delay(1);
}
