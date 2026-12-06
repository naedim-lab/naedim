#pragma once
#include "CaneOrientation.h"

namespace cane {
inline bool patternOn(Pattern pattern, uint32_t age) {
  switch (pattern) {
    case Pattern::Off:
      return false;
    case Pattern::Steady:
    case Pattern::Alarm:
      return true;
    case Pattern::SlowPulse:
      return age % 600 < 250;
    case Pattern::FastPulse:
      return age % 250 < 150;
    case Pattern::Tick:
      return age < 100;
    case Pattern::Sos: {
      constexpr uint16_t on[] = {100, 100, 100, 300, 300, 300, 100, 100, 100};
      uint32_t phase = age % 3000;
      for (uint8_t i = 0; i < 9; ++i) {
        if (phase < on[i]) return true;
        phase -= on[i];
        if (phase < 100) return false;
        phase -= 100;
      }
      return false;
    }
  }
  return false;
}
inline Motors render(const Command& c, uint32_t age) { return patternOn(c.pattern, age) ? c.motors : Motors{}; }
inline bool sameOutput(const Command& a, const Command& b) {
  return a.pattern == b.pattern && a.motors.left == b.motors.left && a.motors.center == b.motors.center &&
         a.motors.right == b.motors.right;
}
class Controller {
 public:
  explicit Controller(bool hasTof = true) : hasTof_(hasTof) {}
  void onImu(const ImuSample& s) {
    imu_ = s;
    haveImu_ = true;
  }
  void onTof(const TofFrame& f) {
    tofAt_ = f.capturedAt;
    haveTof_ = true;
    uint8_t valid = 0;
    for (uint8_t zone : f.zones) valid += zone && zone != 255;
    blind_ = valid < 4;
  }
  bool onCommand(const uint8_t* p, size_t len, Source source, uint32_t now) {
    Command next;
    if (!decodeCommand(p, len, next)) return false;
    if (phoneFresh(now)) {
      if (source != owner_) return false;
      uint8_t delta = next.seq - phone_.seq;
      if (!delta || delta >= 128) return false;
    }
    if (!phoneFresh(now) || !sameOutput(phone_, next)) phonePatternAt_ = now;
    phone_ = next;
    phoneAt_ = now;
    owner_ = source;
    havePhone_ = true;
    lastSeq_ = next.seq;
    return true;
  }
  void disconnect(Source source) {
    if (havePhone_ && owner_ == source) havePhone_ = false;
  }
  bool phoneFresh(uint32_t now) const { return havePhone_ && elapsed(now, phoneAt_) < phone_.ttlMs; }
  bool tofFresh(uint32_t now) const { return haveTof_ && elapsed(now, tofAt_) < kTofStaleMs; }
  bool imuFresh(uint32_t now) const { return haveImu_ && elapsed(now, imu_.capturedAt) < kImuStaleMs; }
  bool blind(uint32_t now) const { return !tofFresh(now) || blind_; }
  uint8_t lastSeq() const { return lastSeq_; }
  Motors step(uint32_t now) { return phoneFresh(now) ? render(phone_, elapsed(now, phonePatternAt_)) : Motors{}; }
  Status status(uint32_t now, uint32_t uptimeSeconds, uint8_t battery, bool charging, bool hapticFeedbackOk,
                uint8_t rate) const {
    Status s;
    s.battery = battery;
    s.charging = charging;
    s.sensorOk = hasTof_ && tofFresh(now) && !blind_;
    s.imuOk = hasTof_ && imuFresh(now);
    s.hapticOk = hapticFeedbackOk;
    s.phoneOwnsPad = phoneFresh(now) && !phone_.silent();
    s.lastHapticSeq = lastSeq_;
    s.rateHz = rate;
    s.uptimeSeconds = uptimeSeconds;
    return s;
  }

 private:
  bool hasTof_, haveTof_ = false, haveImu_ = false, blind_ = true, havePhone_ = false;
  ImuSample imu_;
  Command phone_;
  Source owner_ = Source::Ble;
  uint32_t tofAt_ = 0;
  uint32_t phoneAt_ = 0, phonePatternAt_ = 0;
  uint8_t lastSeq_ = 0;
};
class Uptime {
 public:
  uint32_t seconds(uint32_t now) {
    if (started_)
      totalMs_ += elapsed(now, last_);
    else {
      totalMs_ = now;
      started_ = true;
    }
    last_ = now;
    return static_cast<uint32_t>(totalMs_ / 1000);
  }

 private:
  bool started_ = false;
  uint32_t last_ = 0;
  uint64_t totalMs_ = 0;
};
}  // namespace cane
