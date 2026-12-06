#pragma once
#include "CaneProtocol.h"

namespace cane {
constexpr float kDeg = 57.2957795131f;
struct MagCalibration {
  bool enabled = false;
  Vec3 offset;
  Vec3 scale{1, 1, 1};
  float declinationDeg = 0;
};
// Body axes match the phone's projection: x right, y optical forward, z up.
class Orientation {
 public:
  bool update(Vec3 a, Vec3 gyro, const Vec3* mag, const MagCalibration& calibration, uint32_t now, ImuSample& out) {
    if (!a.finite() || !gyro.finite()) return false;
    const float magnitude = a.norm();
    if (!started_ || elapsed(now, lastAt_) > kImuStaleMs) {
      if (magnitude < .8f || magnitude > 1.2f) return false;
      float p = atan2f(a.y, sqrtf(a.x * a.x + a.z * a.z));
      float r = atan2f(-a.x, a.z);
      w_ = cosf(p / 2) * cosf(r / 2);
      x_ = sinf(p / 2) * cosf(r / 2);
      y_ = cosf(p / 2) * sinf(r / 2);
      z_ = sinf(p / 2) * sinf(r / 2);
      started_ = true;
    } else {
      float dt = elapsed(now, lastAt_) / 1000.f;
      if (dt == 0) return false;
      Vec3 omega{gyro.x / kDeg, gyro.y / kDeg, gyro.z / kDeg};
      if (magnitude > .8f && magnitude < 1.2f) {
        Vec3 measured{a.x / magnitude, a.y / magnitude, a.z / magnitude};
        Vec3 estimated{2 * (x_ * z_ - w_ * y_), 2 * (w_ * x_ + y_ * z_), w_ * w_ - x_ * x_ - y_ * y_ + z_ * z_};
        constexpr float gain = 2.f;
        omega.x += gain * (measured.y * estimated.z - measured.z * estimated.y);
        omega.y += gain * (measured.z * estimated.x - measured.x * estimated.z);
        omega.z += gain * (measured.x * estimated.y - measured.y * estimated.x);
      }
      float dw = (-x_ * omega.x - y_ * omega.y - z_ * omega.z) * dt / 2;
      float dx = (w_ * omega.x + y_ * omega.z - z_ * omega.y) * dt / 2;
      float dy = (w_ * omega.y + z_ * omega.x - x_ * omega.z) * dt / 2;
      float dz = (w_ * omega.z + x_ * omega.y - y_ * omega.x) * dt / 2;
      w_ += dw;
      x_ += dx;
      y_ += dy;
      z_ += dz;
      float norm = sqrtf(w_ * w_ + x_ * x_ + y_ * y_ + z_ * z_);
      w_ /= norm;
      x_ /= norm;
      y_ /= norm;
      z_ /= norm;
    }
    lastAt_ = now;
    out.accel = a;
    out.gyroDps = gyro.norm();
    float sinPitch = 2 * (y_ * z_ + w_ * x_);
    out.pitchDeg = asinf(sinPitch < -1 ? -1 : sinPitch > 1 ? 1 : sinPitch) * kDeg;
    out.rollDeg = atan2f(2 * (w_ * y_ - x_ * z_), 1 - 2 * (x_ * x_ + y_ * y_)) * kDeg;
    out.headingDeg = atan2f(2 * (x_ * y_ - w_ * z_), 1 - 2 * (x_ * x_ + z_ * z_)) * kDeg;
    out.magCalibrated = false;
    if (mag && mag->finite() && calibration.enabled && calibration.offset.finite() && calibration.scale.finite() &&
        calibration.scale.x > 0 && calibration.scale.y > 0 && calibration.scale.z > 0 &&
        isfinite(calibration.declinationDeg)) {
      Vec3 m{(mag->x - calibration.offset.x) * calibration.scale.x,
             (mag->y - calibration.offset.y) * calibration.scale.y,
             (mag->z - calibration.offset.z) * calibration.scale.z};
      float p = out.pitchDeg / kDeg, r = out.rollDeg / kDeg;
      float horizontalX = cosf(r) * m.x + sinf(r) * m.z;
      float horizontalY = cosf(p) * m.y - sinf(p) * (-sinf(r) * m.x + cosf(r) * m.z);
      float field = m.norm();
      if (field >= 15 && field <= 100 && hypotf(horizontalX, horizontalY) >= 5) {
        out.headingDeg = atan2f(-horizontalX, horizontalY) * kDeg + calibration.declinationDeg;
        out.magCalibrated = true;
      }
    }
    out.headingDeg = fmodf(out.headingDeg + 720.f, 360.f);
    out.capturedAt = now;
    return true;
  }

 private:
  bool started_ = false;
  uint32_t lastAt_ = 0;
  float w_ = 1, x_ = 0, y_ = 0, z_ = 0;
};
}  // namespace cane
