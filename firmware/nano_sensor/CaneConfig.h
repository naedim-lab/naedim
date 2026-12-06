#pragma once
#ifndef CANE_IMU_REV2
#define CANE_IMU_REV2 0
#endif
#ifndef CANE_SIMULATION
#define CANE_SIMULATION 0
#endif
#ifndef CANE_ENABLE_WATCHDOG
#define CANE_ENABLE_WATCHDOG 1
#endif
#ifndef CANE_ENABLE_BLE
#define CANE_ENABLE_BLE 1
#endif
#ifndef CANE_TOF_VL53L0X
#define CANE_TOF_VL53L0X 0
#endif

constexpr uint8_t kTofAddress = 0x29;
// The phone projects the single-zone reading from rows 6–7, columns 3–4. Other zones stay unknown.
constexpr uint8_t kSingleZoneRows[2] = {6, 7}, kSingleZoneCols[2] = {3, 4};
constexpr uint8_t kTofRateHz = 15;
// Map signed Arduino axes (±1=x, ±2=y, ±3=z) into x right, y optical forward, z up. Use a proper rotation.
constexpr int8_t kBodyAxes[3] = {1, 2, 3};
constexpr bool bodyAxesAreRotation() {
  int axes[3] = {};
  int parity = 1;
  for (int i = 0; i < 3; ++i) {
    if (!kBodyAxes[i] || kBodyAxes[i] < -3 || kBodyAxes[i] > 3) return false;
    axes[i] = kBodyAxes[i] < 0 ? -kBodyAxes[i] : kBodyAxes[i];
    if (kBodyAxes[i] < 0) parity = -parity;
  }
  for (int i = 0; i < 3; ++i)
    for (int j = i + 1; j < 3; ++j) {
      if (axes[i] == axes[j]) return false;
      if (axes[i] > axes[j]) parity = -parity;
    }
  return parity == 1;
}
static_assert(bodyAxesAreRotation(), "IMU body axes must form a proper signed rotation");
// Enable calibration only after measuring the assembled cane's offsets, scales, and mounting.
constexpr cane::MagCalibration kMagCalibration = {};

constexpr int kBatteryAdcPin = -1;
constexpr int kChargingPin = -1;  // active LOW
constexpr float kAdcReferenceVolts = 3.3f;
constexpr float kBatteryDividerRatio = 2.f;
constexpr float kBatteryEmptyVolts = 3.3f, kBatteryFullVolts = 4.2f;

constexpr char kServiceUuid[] = "c0de0001-7e57-4c4e-8a5e-5ca4e0000000";
constexpr char kTofUuid[] = "c0de0002-7e57-4c4e-8a5e-5ca4e0000000";
constexpr char kImuUuid[] = "c0de0003-7e57-4c4e-8a5e-5ca4e0000000";
constexpr char kStatusUuid[] = "c0de0004-7e57-4c4e-8a5e-5ca4e0000000";
constexpr char kDiagnosticsUuid[] = "c0de0006-7e57-4c4e-8a5e-5ca4e0000000";
// BLE characteristics 0005, 0007 and 0008 are retired and reserved.
