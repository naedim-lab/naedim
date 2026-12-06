#pragma once
#include <stdint.h>
#include <stddef.h>
#include <math.h>

namespace cane {
constexpr uint8_t kZones = 64;
constexpr uint8_t kPacketSize = 20;
constexpr uint8_t kUnknownBattery = 255;
constexpr uint8_t kProtocolVersion = 3;
constexpr uint32_t kTofStaleMs = 300;
constexpr uint32_t kImuStaleMs = 200;
inline uint32_t elapsed(uint32_t now, uint32_t then) { return now - then; }
inline uint8_t maximum(uint8_t a, uint8_t b) { return a > b ? a : b; }
inline void put16(uint8_t* p, uint16_t v) {
  p[0] = v;
  p[1] = v >> 8;
}
inline void put32(uint8_t* p, uint32_t v) {
  for (uint8_t i = 0; i < 4; ++i) p[i] = v >> (8 * i);
}
inline int16_t scaledSigned(float v, float scale) {
  if (!isfinite(v)) return 0;
  float n = roundf(v * scale);
  return static_cast<int16_t>(n < -32768 ? -32768 : n > 32767 ? 32767 : n);
}
enum class Pattern : uint8_t { Off, Steady, SlowPulse, FastPulse, Alarm, Tick, Sos };
enum class Source : uint8_t { Ble, Usb, CameraHttp };
struct Motors {
  uint8_t left = 0, center = 0, right = 0;
};
struct Command {
  Motors motors;
  Pattern pattern = Pattern::Off;
  uint16_t ttlMs = 0;
  uint8_t seq = 0;
  bool silent() const { return pattern == Pattern::Off || !(motors.left || motors.center || motors.right); }
};
inline bool decodeCommand(const uint8_t* p, size_t len, Command& out) {
  if (len != 6 || p[3] > static_cast<uint8_t>(Pattern::Sos)) return false;
  if (!p[4] && p[3] && (p[0] || p[1] || p[2])) return false;
  out.motors = Motors{p[0], p[1], p[2]};
  out.pattern = static_cast<Pattern>(p[3]);
  if (out.pattern == Pattern::Alarm || out.pattern == Pattern::Sos) {
    uint8_t intensity = maximum(maximum(p[0], p[1]), p[2]);
    out.motors = Motors{intensity, intensity, intensity};
  }
  out.ttlMs = static_cast<uint16_t>(p[4]) * 10;
  out.seq = p[5];
  return true;
}
struct TofFrame {
  uint8_t seq = 0;
  uint8_t zones[kZones] = {};  // 0=no target, 255=invalid, 1..254=20 mm/unit.
  uint32_t capturedAt = 0;
};
inline uint8_t encodeDistance(int16_t mm, uint8_t status, uint8_t targets) {
  if (!targets) return 0;
  if (status != 5 || mm <= 0 || mm > 5080) return 255;
  int units = (mm + 10) / 20;
  return static_cast<uint8_t>(units < 1 ? 1 : units);
}
inline void encodeTofPacket(const TofFrame& f, uint8_t packetIndex, uint32_t now, uint8_t out[kPacketSize]) {
  out[0] = f.seq;
  out[1] = 0x77;
  out[2] = packetIndex * 2;
  uint32_t age = elapsed(now, f.capturedAt);
  out[3] = age > 255 ? 255 : age;
  for (uint8_t i = 0; i < 16; ++i) out[i + 4] = f.zones[packetIndex * 16 + i];
}
struct Vec3 {
  float x = 0, y = 0, z = 0;
  float norm() const { return sqrtf(x * x + y * y + z * z); }
  bool finite() const { return isfinite(x) && isfinite(y) && isfinite(z); }
};
struct ImuSample {
  uint8_t seq = 0;
  float pitchDeg = 0, rollDeg = 0, headingDeg = 0;
  Vec3 accel;
  float gyroDps = 0;
  bool magCalibrated = false;
  uint32_t capturedAt = 0;
};
inline void encodeImu(const ImuSample& s, uint8_t out[16]) {
  out[0] = s.seq;
  out[1] = s.magCalibrated ? 1 : 0;
  put16(out + 2, static_cast<uint16_t>(scaledSigned(s.pitchDeg, 100)));
  put16(out + 4, static_cast<uint16_t>(scaledSigned(s.rollDeg, 100)));
  float heading = isfinite(s.headingDeg) ? fmodf(s.headingDeg, 360.f) : 0;
  if (heading < 0) heading += 360;
  put16(out + 6, static_cast<uint16_t>(roundf(heading * 100)) % 36000);
  put16(out + 8, static_cast<uint16_t>(scaledSigned(s.accel.x, 1000)));
  put16(out + 10, static_cast<uint16_t>(scaledSigned(s.accel.y, 1000)));
  put16(out + 12, static_cast<uint16_t>(scaledSigned(s.accel.z, 1000)));
  float rate = isfinite(s.gyroDps) ? roundf(s.gyroDps * 10) : 0;
  put16(out + 14, static_cast<uint16_t>(rate < 0 ? 0 : rate > 65535 ? 65535 : rate));
}
struct Status {
  uint8_t battery = kUnknownBattery;
  bool charging = false, sensorOk = false, imuOk = false;
  bool hapticOk = false, hapticSupervised = false, phoneOwnsPad = false;
  uint8_t rateHz = 0, lastHapticSeq = 0;
  uint32_t uptimeSeconds = 0;
};
inline void encodeStatus(const Status& s, uint8_t out[12]) {
  out[0] = kProtocolVersion;
  out[1] = s.battery;
  out[2] = (s.charging ? 1 : 0) | (s.sensorOk ? 2 : 0) | (s.imuOk ? 4 : 0) | (s.hapticOk ? 8 : 0) |
           (s.phoneOwnsPad ? 16 : 0) | (s.hapticSupervised ? 32 : 0);
  out[3] = 0;
  out[4] = 2;
  out[5] = 0;
  out[6] = s.rateHz;
  out[7] = s.lastHapticSeq;
  put32(out + 8, s.uptimeSeconds);
}
inline void encodeAck(const uint8_t* command, size_t len, bool accepted, uint8_t out[2]) {
  out[0] = len == 6 ? command[5] : 0;
  out[1] = accepted ? 1 : 0;
}
}  // namespace cane
