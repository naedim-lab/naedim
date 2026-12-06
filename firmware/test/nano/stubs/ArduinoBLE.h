#pragma once
#include <stdint.h>
#include <vector>
#include <string>
constexpr uint16_t BLERead = 1, BLENotify = 2, BLEWrite = 4, BLEWriteWithoutResponse = 8;
inline bool fakeConnected = false;
inline std::vector<std::pair<std::string, std::vector<uint8_t>>> notifications;
class BLECharacteristic {
 public:
  BLECharacteristic(const char* uuid, uint16_t, int, bool = false) : uuid_(uuid) {}
  bool subscribed() const { return fakeConnected; }
  int writeValue(const uint8_t* p, int n) {
    value_.assign(p, p + n);
    ++writes;
    if (fakeConnected) notifications.emplace_back(uuid_, value_);
    return 1;
  }
  bool written() {
    bool result = pending_;
    pending_ = false;
    return result;
  }
  const uint8_t* value() const { return value_.data(); }
  int valueLength() const { return static_cast<int>(value_.size()); }
  void receive(std::vector<uint8_t> bytes) {
    value_ = bytes;
    pending_ = true;
  }
  uint32_t writes = 0;

 private:
  std::string uuid_;
  std::vector<uint8_t> value_;
  bool pending_ = false;
};
class BLEService {
 public:
  explicit BLEService(const char*) {}
  void addCharacteristic(BLECharacteristic&) {}
};
struct FakeBle {
  bool ready = true;
  uint32_t advertisements = 0;
  bool begin() { return ready; }
  void poll() {}
  bool connected() const { return fakeConnected; }
  void advertise() { ++advertisements; }
  void setLocalName(const char*) {}
  void setAdvertisedService(BLEService&) {}
  void addService(BLEService&) {}
};
inline FakeBle BLE;
