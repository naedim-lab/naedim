#pragma once
#include "CaneProtocol.h"

namespace cane {
enum class Message : uint8_t { Tof = 1, Imu = 2, Status = 3, Diagnostics = 4, Haptic = 16, Ack = 17 };
inline uint16_t crcByte(uint16_t crc, uint8_t b) {
  crc ^= static_cast<uint16_t>(b) << 8;
  for (uint8_t i = 0; i < 8; ++i) crc = crc & 0x8000 ? (crc << 1) ^ 0x1021 : crc << 1;
  return crc;
}
inline size_t encodeSerial(Message type, const uint8_t* body, uint8_t len, uint8_t out[26]) {
  if (len > kPacketSize) return 0;
  out[0] = 0xAA;
  out[1] = 0x55;
  out[2] = static_cast<uint8_t>(type);
  out[3] = len;
  uint16_t crc = crcByte(crcByte(0xffff, out[2]), len);
  for (uint8_t i = 0; i < len; ++i) {
    out[4 + i] = body[i];
    crc = crcByte(crc, body[i]);
  }
  put16(out + 4 + len, crc);
  return len + 6;
}
class SerialParser {
 public:
  bool add(uint8_t b, uint32_t now) {
    if (state_ && elapsed(now, lastAt_) > 100) reset();
    lastAt_ = now;
    switch (state_) {
      case 0:
        if (b == 0xAA) state_ = 1;
        break;
      case 1:
        if (b == 0x55)
          state_ = 2;
        else if (b != 0xAA)
          reset();
        break;
      case 2:
        type_ = b;
        crc_ = crcByte(0xffff, b);
        state_ = 3;
        break;
      case 3:
        if (b > kPacketSize) {
          ++errors_;
          reset();
          break;
        }
        len_ = b;
        pos_ = 0;
        crc_ = crcByte(crc_, b);
        state_ = len_ ? 4 : 5;
        break;
      case 4:
        body_[pos_++] = b;
        crc_ = crcByte(crc_, b);
        if (pos_ == len_) state_ = 5;
        break;
      case 5:
        low_ = b;
        state_ = 6;
        break;
      case 6: {
        bool ok = crc_ == (static_cast<uint16_t>(b) << 8 | low_);
        if (!ok) ++errors_;
        reset();
        return ok;
      }
    }
    return false;
  }
  Message type() const { return static_cast<Message>(type_); }
  uint8_t length() const { return len_; }
  const uint8_t* body() const { return body_; }
  uint32_t errors() const { return errors_; }

 private:
  void reset() { state_ = 0; }
  uint8_t state_ = 0, type_ = 0, len_ = 0, pos_ = 0, low_ = 0, body_[kPacketSize] = {};
  uint16_t crc_ = 0xffff;
  uint32_t lastAt_ = 0, errors_ = 0;
};
}  // namespace cane
