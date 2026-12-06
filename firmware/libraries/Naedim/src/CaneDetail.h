#pragma once
#include <stdint.h>

namespace cane {
// Buffered frames keep their old size after the switch. The sketch passes each to take() until one fits.
class DetailCapture {
 public:
  static constexpr uint16_t kMinWidth = 800;
  static constexpr uint32_t kTimeoutMs = 1500;
  static constexpr uint32_t kMinIntervalMs = 2500;

  enum class Action : uint8_t { None, SwitchUp, SwitchDown };

  bool request(uint8_t id, uint32_t now) {
    if (state_ != State::Idle) return false;
    if (haveEnded_ && now - endedAt_ < kMinIntervalMs) return false;
    id_ = id;
    state_ = State::Requested;
    failed_ = false;
    return true;
  }

  Action poll(uint32_t now) {
    switch (state_) {
      case State::Requested:
        state_ = State::Waiting;
        switchedAt_ = now;
        return Action::SwitchUp;
      case State::Waiting:
        if (now - switchedAt_ <= kTimeoutMs) return Action::None;
        failed_ = true;
        finish(now);
        return Action::SwitchDown;
      case State::Taken:
        finish(now);
        return Action::SwitchDown;
      default:
        return Action::None;
    }
  }

  bool take(uint16_t width, uint32_t capturedAt) {
    if (state_ != State::Waiting) return false;
    if (width < kMinWidth || static_cast<int32_t>(capturedAt - switchedAt_) < 0) return false;
    state_ = State::Taken;
    return true;
  }

  bool active() const { return state_ != State::Idle; }
  uint8_t id() const { return id_; }
  bool failed() const { return failed_; }

 private:
  enum class State : uint8_t { Idle, Requested, Waiting, Taken };
  void finish(uint32_t now) {
    state_ = State::Idle;
    endedAt_ = now;
    haveEnded_ = true;
  }
  State state_ = State::Idle;
  uint8_t id_ = 0;
  bool failed_ = false, haveEnded_ = false;
  uint32_t switchedAt_ = 0, endedAt_ = 0;
};
}  // namespace cane
