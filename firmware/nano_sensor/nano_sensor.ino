#include <Arduino.h>
#include <Naedim.h>
#if defined(SERIAL_CDC)
#include <USB/PluggableUSBSerial.h>
#endif
#include "CaneConfig.h"
#include <Wire.h>
#if CANE_ENABLE_BLE
#include <ArduinoBLE.h>
#endif
#if !CANE_SIMULATION
#if CANE_TOF_VL53L0X
#include <VL53L0X.h>
#else
#include <SparkFun_VL53L5CX_Library.h>
#endif
#if CANE_IMU_REV2
#include <Arduino_BMI270_BMM150.h>
#else
#include <Arduino_LSM9DS1.h>
#endif
#endif
#if CANE_ENABLE_WATCHDOG
#include <nrf.h>
#endif

cane::Controller controller(true);
cane::Orientation orientation;
cane::Uptime uptime;
cane::TofFrame latestTof, sendingTof;
bool tofPending = false;
cane::ImuSample latestImu;
bool imuReady = false, tofReady = false, bleReady = false, wasConnected = false;
uint32_t tofErrors = 0, imuErrors = 0, txDrops = 0;
uint32_t lastImuSent = 0, lastStatus = 0, lastDiagnostics = 0, lastRestart = 0;
uint32_t lastTofAcquired = 0, lastTofPoll = 0, lastImuPoll = 0;
uint16_t framesInWindow = 0;
uint8_t tofPacketIndex = 4, tofSeq = 0, imuSeq = 0;
// The phone detects drops from published sample sequence gaps. Count publications separately from fusion updates.
uint8_t lastPublishedImuSeq = 0, imuWireSeq = 0;
bool havePublishedImu = false;
uint32_t lastTofNotify = 0;
#if !CANE_SIMULATION
#if CANE_TOF_VL53L0X
VL53L0X tof;
#else
SparkFun_VL53L5CX tof;
VL53L5CX_ResultsData rawTof;
#endif
cane::Vec3 rawMag;
uint32_t magAt = 0;
bool haveMag = false;
#endif
#if CANE_ENABLE_BLE
BLEService sensorService(kServiceUuid);
BLECharacteristic tofCharacteristic(kTofUuid, BLERead | BLENotify, 20);
BLECharacteristic imuCharacteristic(kImuUuid, BLERead | BLENotify, 16, true);
BLECharacteristic statusCharacteristic(kStatusUuid, BLERead | BLENotify, 12, true);
BLECharacteristic diagnosticsCharacteristic(kDiagnosticsUuid, BLERead | BLENotify, 20, true);
#endif

void acceptImu(const cane::ImuSample& sample) { controller.onImu(sample); }
void acceptTof(const cane::TofFrame& frame) { controller.onTof(frame); }
// Use USB CDC directly because mbed Serial writes can block until the host reads.
uint32_t offerUsb(uint8_t* bytes, uint32_t length) {
#if defined(SERIAL_CDC)
  uint32_t sent = 0;
  _SerialUSB.send_nb(bytes, length, &sent, true);
  return sent;
#else
  int space = Serial.availableForWrite();
  if (space <= 0) return 0;
  return Serial.write(bytes, length < static_cast<uint32_t>(space) ? length : space);
#endif
}
uint8_t usbTx[256];
uint16_t usbTxHead = 0, usbTxLength = 0;
void flushUsb() {
  if (!usbTxLength) return;
  if (!Serial) {
    usbTxLength = 0;
    return;
  }
  uint16_t run = sizeof(usbTx) - usbTxHead;
  uint32_t sent = offerUsb(usbTx + usbTxHead, usbTxLength < run ? usbTxLength : run);
  usbTxHead = (usbTxHead + sent) % sizeof(usbTx);
  usbTxLength -= sent;
}
void sendUsb(cane::Message type, const uint8_t* bytes, uint8_t length) {
  if (!Serial) return;
  uint8_t framed[26];
  size_t n = cane::encodeSerial(type, bytes, length, framed);
  if (usbTxLength + n > sizeof(usbTx)) {
    ++txDrops;
    return;
  }
  for (size_t i = 0; i < n; ++i) usbTx[(usbTxHead + usbTxLength++) % sizeof(usbTx)] = framed[i];
  flushUsb();
}
uint8_t batteryPercent() {
  if (kBatteryAdcPin < 0) return cane::kUnknownBattery;
  float volts = analogRead(kBatteryAdcPin) * kAdcReferenceVolts / 4095.f * kBatteryDividerRatio;
  float pct = (volts - kBatteryEmptyVolts) * 100 / (kBatteryFullVolts - kBatteryEmptyVolts);
  return static_cast<uint8_t>(pct < 0 ? 0 : pct > 100 ? 100 : pct);
}
void pollRadio() {
#if CANE_ENABLE_BLE
  if (bleReady) {
    BLE.poll();
    bool connected = BLE.connected();
    if (wasConnected && !connected) BLE.advertise();
    wasConnected = connected;
  }
#endif
}

#if !CANE_SIMULATION
cane::Vec3 bodyAxes(cane::Vec3 v) {
  float axes[3] = {v.x, v.y, v.z};
  float result[3];
  for (uint8_t i = 0; i < 3; ++i) {
    int8_t axis = kBodyAxes[i];
    result[i] = axes[(axis > 0 ? axis : -axis) - 1] * (axis > 0 ? 1 : -1);
  }
  return cane::Vec3{result[0], result[1], result[2]};
}
void readSensors(uint32_t now) {
  if (imuReady && cane::elapsed(now, lastImuPoll) >= 5) {
    lastImuPoll = now;
    if (IMU.magneticFieldAvailable()) {
      cane::Vec3 m;
      if (IMU.readMagneticField(m.x, m.y, m.z) && m.finite()) {
        rawMag = bodyAxes(m);
        magAt = now;
        haveMag = true;
      }
    }
    if (IMU.accelerationAvailable() && IMU.gyroscopeAvailable()) {
      cane::Vec3 a, g;
      if (IMU.readAcceleration(a.x, a.y, a.z) && IMU.readGyroscope(g.x, g.y, g.z) &&
          orientation.update(bodyAxes(a), bodyAxes(g), haveMag && cane::elapsed(now, magAt) < 200 ? &rawMag : nullptr,
                             kMagCalibration, now, latestImu)) {
        latestImu.seq = imuSeq++;
        acceptImu(latestImu);
      } else
        ++imuErrors;
    }
  }
  if (tofReady && cane::elapsed(now, lastTofPoll) >= 5) {
    lastTofPoll = now;
#if CANE_TOF_VL53L0X
    if (tof.readReg(VL53L0X::RESULT_INTERRUPT_STATUS) & 0x07) {
      uint8_t rangeStatus = (tof.readReg(VL53L0X::RESULT_RANGE_STATUS) & 0x78) >> 3;
      uint16_t mm = tof.readRangeContinuousMillimeters();
      if (!tof.timeoutOccurred() && tof.last_status == 0) {
        uint8_t zone = cane::encodeDistance(mm, rangeStatus == 11 ? 5 : 0, 1);
        for (uint8_t i = 0; i < cane::kZones; ++i) latestTof.zones[i] = 255;
        for (uint8_t row : kSingleZoneRows)
          for (uint8_t col : kSingleZoneCols) latestTof.zones[row * 8 + col] = zone;
        latestTof.seq = tofSeq++;
        latestTof.capturedAt = now - (1000 / kTofRateHz + 1);
        lastTofAcquired = now;
        acceptTof(latestTof);
        tofPending = true;
        ++framesInWindow;
      } else
        ++tofErrors;
    }
    if (cane::elapsed(now, lastTofAcquired) > 1000 && cane::elapsed(now, lastRestart) > 5000) {
      lastRestart = now;
      ++tofErrors;
      tof.stopContinuous();
      tof.startContinuous(1000 / kTofRateHz);
    }
#else
    if (tof.isDataReady()) {
      if (tof.getRangingData(&rawTof)) {
        // SparkFun uses increasing rows and decreasing columns. Verify orientation against a physical target.
        for (uint8_t row = 0; row < 8; ++row)
          for (uint8_t col = 0; col < 8; ++col) {
            uint8_t source = row * 8 + (7 - col);
            latestTof.zones[row * 8 + col] = cane::encodeDistance(
                rawTof.distance_mm[source], rawTof.target_status[source], rawTof.nb_target_detected[source]);
          }
        latestTof.seq = tofSeq++;
        latestTof.capturedAt = now - (1000 / kTofRateHz + 1);
        lastTofAcquired = now;
        acceptTof(latestTof);
        tofPending = true;
        ++framesInWindow;
      } else
        ++tofErrors;
    }
    // Restart ranging without begin(), which reloads firmware and allocates memory.
    if (cane::elapsed(now, lastTofAcquired) > 1000 && cane::elapsed(now, lastRestart) > 5000) {
      lastRestart = now;
      ++tofErrors;
      if (tof.isConnected()) {
        tof.stopRanging();
        tof.startRanging();
      }
    }
#endif
  }
}
#else
void readSensors(uint32_t now) {
  uint32_t phase = (now / 2500) % 8;
  if (cane::elapsed(now, lastImuPoll) >= 10) {
    lastImuPoll = now;
    constexpr float p = -8 / cane::kDeg;
    if (orientation.update(cane::Vec3{0, sinf(p), cosf(p)}, cane::Vec3{}, nullptr, kMagCalibration, now, latestImu)) {
      latestImu.seq = imuSeq++;
      acceptImu(latestImu);
    }
  }
  if (phase == 6 || cane::elapsed(now, lastTofAcquired) < 1000 / kTofRateHz) return;
  lastTofAcquired = now;
  for (uint8_t i = 0; i < 64; ++i) latestTof.zones[i] = phase == 5 ? 255 : 0;
  if (phase != 5)
    for (uint8_t col = 0; col < 8; ++col) {
      latestTof.zones[6 * 8 + col] = 110;
      latestTof.zones[7 * 8 + col] = 87;
    }
  if (phase >= 1 && phase <= 4) {
    uint8_t col = phase == 1 ? 0 : phase == 3 ? 6 : 3;
    latestTof.zones[2 * 8 + col] = phase == 4 ? 15 : phase == 2 ? 35 : 60;
    latestTof.zones[2 * 8 + col + 1] = latestTof.zones[2 * 8 + col];
  }
  latestTof.seq = tofSeq++;
  latestTof.capturedAt = now;
  acceptTof(latestTof);
  tofPending = true;
  ++framesInWindow;
}
#endif

void publish(uint32_t now, uint32_t seconds) {
  // The phone rejects saturated ages. Finish each in-flight frame so slow BLE links still deliver all its rows.
  if (tofPacketIndex >= 4 && tofPending) {
    sendingTof = latestTof;
    tofPacketIndex = 0;
    tofPending = false;
  }
  if (tofPacketIndex < 4 && cane::elapsed(now, sendingTof.capturedAt) > 255) {
    tofPacketIndex = 4;
    ++txDrops;
  }
  if (tofPacketIndex < 4 && cane::elapsed(now, lastTofNotify) >= 5) {
    lastTofNotify = now;
    uint8_t packet[20];
    cane::encodeTofPacket(sendingTof, tofPacketIndex++, now, packet);
#if CANE_ENABLE_BLE
    if (bleReady && tofCharacteristic.subscribed() && !tofCharacteristic.writeValue(packet, 20)) ++txDrops;
#endif
    sendUsb(cane::Message::Tof, packet, 20);
  }
  if (controller.imuFresh(now) && cane::elapsed(now, lastImuSent) >= 40 &&
      (!havePublishedImu || latestImu.seq != lastPublishedImuSeq)) {
    lastImuSent = now;
    lastPublishedImuSeq = latestImu.seq;
    havePublishedImu = true;
    cane::ImuSample wire = latestImu;
    wire.seq = imuWireSeq++;
    uint8_t packet[16];
    cane::encodeImu(wire, packet);
#if CANE_ENABLE_BLE
    if (bleReady && !imuCharacteristic.writeValue(packet, 16)) ++txDrops;
#endif
    sendUsb(cane::Message::Imu, packet, 16);
  }
  if (cane::elapsed(now, lastStatus) >= 1000) {
    uint32_t window = cane::elapsed(now, lastStatus);
    lastStatus = now;
    uint32_t rate = static_cast<uint32_t>(framesInWindow) * 1000 / window;
    framesInWindow = 0;
    uint8_t battery = batteryPercent();
    bool charging = kChargingPin >= 0 && digitalRead(kChargingPin) == LOW;
    cane::Status s = controller.status(now, seconds, battery, charging, false, rate > 255 ? 255 : rate);
    uint8_t packet[12];
    cane::encodeStatus(s, packet);
#if CANE_ENABLE_BLE
    if (bleReady && !statusCharacteristic.writeValue(packet, 12)) ++txDrops;
#endif
    sendUsb(cane::Message::Status, packet, 12);
  }
  if (cane::elapsed(now, lastDiagnostics) >= 1000) {
    lastDiagnostics = now;
    uint8_t packet[20] = {1, static_cast<uint8_t>(CANE_SIMULATION), static_cast<uint8_t>(bleReady ? 1 : 0),
                          static_cast<uint8_t>(controller.blind(now))};
    cane::put32(packet + 4, tofErrors);
    cane::put32(packet + 8, imuErrors);
    cane::put32(packet + 12, 0);
    cane::put32(packet + 16, txDrops);
#if CANE_ENABLE_BLE
    if (bleReady) diagnosticsCharacteristic.writeValue(packet, 20);
#endif
    sendUsb(cane::Message::Diagnostics, packet, 20);
  }
}

void setup() {
  analogReadResolution(12);
  if (kChargingPin >= 0) pinMode(kChargingPin, INPUT_PULLUP);
  Serial.begin(115200);
#if CANE_ENABLE_BLE
  bleReady = BLE.begin();
  if (bleReady) {
    BLE.setLocalName(CANE_SIMULATION ? "Naedim-Sensor-SIM" : "Naedim-Sensor");
    BLE.setAdvertisedService(sensorService);
    sensorService.addCharacteristic(tofCharacteristic);
    sensorService.addCharacteristic(imuCharacteristic);
    sensorService.addCharacteristic(statusCharacteristic);
    sensorService.addCharacteristic(diagnosticsCharacteristic);
    BLE.addService(sensorService);
    uint8_t status[12];
    cane::encodeStatus(cane::Status{}, status);
    statusCharacteristic.writeValue(status, 12);
  }
#endif
#if !CANE_SIMULATION
  Wire.begin();
  Wire.setClock(400000);
  imuReady = IMU.begin();
  // Start the watchdog after sensor initialization, which can take about 10 seconds per upload.
  for (uint8_t attempt = 0; attempt < 3 && !tofReady; ++attempt) {
    if (attempt) delay(1000);
#if CANE_TOF_VL53L0X
    tof.setBus(&Wire);
    tof.setTimeout(100);
    // The default ~1.2 m range falls short of the phone's 1.5 m caution distance.
    tofReady = tof.init() && tof.setSignalRateLimit(0.1f) &&
               tof.setVcselPulsePeriod(VL53L0X::VcselPeriodPreRange, 18) &&
               tof.setVcselPulsePeriod(VL53L0X::VcselPeriodFinalRange, 14) && tof.setMeasurementTimingBudget(50000);
    if (tofReady) tof.startContinuous(1000 / kTofRateHz);
#else
    tofReady = tof.begin(kTofAddress, Wire) && tof.setResolution(64) && tof.setRangingFrequency(kTofRateHz) &&
               tof.startRanging();
#endif
    if (!tofReady) ++tofErrors;
  }
#else
  imuReady = tofReady = true;
#endif
  uint32_t now = millis();
  lastStatus = lastDiagnostics = lastRestart = lastTofAcquired = now;
#if CANE_ENABLE_BLE
  if (bleReady) BLE.advertise();
#endif
#if CANE_ENABLE_WATCHDOG
  NRF_WDT->CONFIG = 1;  // Keep running during CPU sleep, pause under debugger.
  NRF_WDT->CRV = 4 * 32768;
  NRF_WDT->RREN = 1;
  NRF_WDT->TASKS_START = 1;
#endif
}

void loop() {
  uint32_t now = millis();
  uint32_t seconds = uptime.seconds(now);
  pollRadio();
  readSensors(now);
  publish(millis(), seconds);
  flushUsb();
#if CANE_ENABLE_WATCHDOG
  NRF_WDT->RR[0] = 0x6E524635;
#endif
  delay(1);
}
