#define CANE_SIMULATION 1
#define CANE_ENABLE_WATCHDOG 0
#include "../../nano_sensor/nano_sensor.ino"
#include <iostream>
#include <stdexcept>

void expect(bool ok, const char* why) {
  if (!ok) throw std::runtime_error(why);
}
int main() {
  try {
    setup();
    fakeTime = 20000;
    loop();
    fakeConnected = true;
    loop();
    uint32_t ads = BLE.advertisements;
    fakeConnected = false;
    loop();
    expect(BLE.advertisements == ads + 1, "disconnect did not advertise again");
    fakeConnected = true;
    loop();
    sendingTof.capturedAt = fakeTime - 1000;
    tofPacketIndex = 0;
    uint32_t before = tofCharacteristic.writes;
    publish(fakeTime, 20);
    expect(tofPacketIndex == 4 && tofCharacteristic.writes == before, "stale ToF packet was transmitted");
    // Offer a newer frame before the active frame finishes transmitting.
    latestTof.seq = 70;
    latestTof.capturedAt = fakeTime;
    tofPending = true;
    std::vector<uint8_t> sent;
    for (int i = 0; i < 5; ++i) {
      fakeTime += 5;
      publish(fakeTime, 20);
      sent.push_back(tofCharacteristic.value()[0]);
      sent.push_back(tofCharacteristic.value()[2]);
      if (i == 1) {
        latestTof.seq = 71;
        latestTof.capturedAt = fakeTime;
        tofPending = true;
      }
    }
    expect(sent == std::vector<uint8_t>{70, 0, 70, 2, 70, 4, 70, 6, 71, 0}, "newer ToF frame cut one in flight");
    latestImu.capturedAt = fakeTime;
    controller.onImu(latestImu);
    lastImuSent = fakeTime - 50;
    havePublishedImu = true;
    lastPublishedImuSeq = latestImu.seq;
    before = imuCharacteristic.writes;
    publish(fakeTime, 20);
    expect(imuCharacteristic.writes == before, "stale IMU sequence was retransmitted");
    for (uint8_t level : pwm) expect(level == 0, "sensor unit drove an output pin");
    std::cout << "PASS: actual Nano BLE sketch, reconnect, whole ToF frames and stale telemetry\n";
  } catch (const std::exception& e) {
    std::cerr << e.what() << '\n';
    return 1;
  }
}
