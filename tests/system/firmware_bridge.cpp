// Runs the Nano demo sketch and ESP32 pad controller with simulated BLE and time.
#define CANE_SIMULATION 1
#define CANE_ENABLE_WATCHDOG 0
#include "../../firmware/nano_sensor/nano_sensor.ino"
#include <iostream>
#include <sstream>
#include <stdexcept>
#include <string>

std::vector<uint8_t> unhex(const std::string& text) {
  if (text.empty() || text.size() % 2) throw std::runtime_error("expected even-length hex bytes");
  std::vector<uint8_t> result;
  for (size_t i = 0; i < text.size(); i += 2) {
    const std::string pair = text.substr(i, 2);
    if (pair.find_first_not_of("0123456789abcdefABCDEF") != std::string::npos)
      throw std::runtime_error("invalid hex byte");
    result.push_back(static_cast<uint8_t>(std::stoul(pair, nullptr, 16)));
  }
  return result;
}
void jsonBytes(const uint8_t* bytes, size_t length) {
  std::cout << '[';
  for (size_t i = 0; i < length; ++i) {
    if (i) std::cout << ',';
    std::cout << unsigned(bytes[i]);
  }
  std::cout << ']';
}
int main(int argc, char** argv) {
  try {
    if (argc != 2 || (std::string(argv[1]) != "nano" && std::string(argv[1]) != "camera"))
      throw std::runtime_error("usage: firmware_bridge nano|camera");
    const bool nano = std::string(argv[1]) == "nano";
    cane::Controller camera(false);
    Serial.open = false;
    if (nano) setup();
    std::string line;
    while (std::getline(std::cin, line)) {
      std::istringstream input(line);
      std::string operation, argument;
      input >> operation;
      bool accepted = true;
      if (operation == "tick" || operation == "freeze") {
        uint32_t target;
        if (!(input >> target) || target < fakeTime || target - fakeTime > 60000)
          throw std::runtime_error("time must advance by 0..60000 ms");
        if (nano && operation == "tick")
          while (fakeTime < target) loop();
        else
          fakeTime = target;
      } else if (operation == "connect" || operation == "disconnect") {
        if (nano) {
          fakeConnected = operation == "connect";
          loop();
        } else if (operation == "disconnect")
          camera.disconnect(cane::Source::CameraHttp);
      } else if (operation == "haptic") {
        if (nano) throw std::runtime_error("the sensor unit has no motors");
        if (!(input >> argument)) throw std::runtime_error("haptic needs hex bytes");
        const auto bytes = unhex(argument);
        accepted = camera.onCommand(bytes.data(), bytes.size(), cane::Source::CameraHttp, fakeTime);
      } else if (operation == "sample") {
        if (!nano || !(input >> argument)) throw std::runtime_error("sample needs a Nano 64-byte grid");
        const auto bytes = unhex(argument);
        if (bytes.size() != 64) throw std::runtime_error("sample needs exactly 64 bytes");
        std::copy(bytes.begin(), bytes.end(), latestTof.zones);
        latestTof.seq = tofSeq++;
        latestTof.capturedAt = fakeTime;
        acceptTof(latestTof);
        tofPending = true;
        for (int i = 0; i < 8 && (tofPending || tofPacketIndex < 4); ++i) {
          fakeTime += 5;
          publish(fakeTime, fakeTime / 1000);
        }
      } else if (operation != "inspect")
        throw std::runtime_error("unknown operation");
      if (input >> argument) throw std::runtime_error("unexpected trailing argument");
      const cane::Motors motors = nano ? cane::Motors{} : camera.step(fakeTime);
      const auto& board = nano ? controller : camera;
      uint8_t status[12];
      cane::encodeStatus(board.status(fakeTime, fakeTime / 1000, cane::kUnknownBattery, false, false, nano ? 15 : 5),
                         status);
      const bool phoneFresh = board.phoneFresh(fakeTime);
      std::cout << "{\"ms\":" << fakeTime << ",\"accepted\":" << (accepted ? "true" : "false")
                << ",\"phone_fresh\":" << (phoneFresh ? "true" : "false") << ",\"motors\":";
      const uint8_t output[] = {motors.left, motors.center, motors.right};
      jsonBytes(output, 3);
      std::cout << ",\"status\":";
      jsonBytes(status, 12);
      std::cout << ",\"notifications\":[";
      bool first = true;
      for (const auto& entry : notifications) {
        if (!first) std::cout << ',';
        first = false;
        std::cout << "{\"characteristic\":\"" << entry.first << "\",\"bytes\":";
        jsonBytes(entry.second.data(), entry.second.size());
        std::cout << '}';
      }
      std::cout << "]}" << std::endl;
      notifications.clear();
    }
  } catch (const std::exception& error) {
    std::cerr << error.what() << '\n';
    return 1;
  }
}
