#define CANE_SIMULATION 1
#define CANE_ENABLE_WATCHDOG 0
#define CANE_ENABLE_BLE 0
#include "../../nano_sensor/nano_sensor.ino"
#include <iostream>
#include <stdexcept>
#include <fstream>
#include <string>

void expect(bool ok, const char* message) {
  if (!ok) throw std::runtime_error(message);
}
void inject(uint8_t seq, uint8_t pattern, cane::Motors m, uint8_t ttl = 60) {
  uint8_t body[] = {m.left, m.center, m.right, pattern, ttl, seq}, bytes[26];
  size_t n = cane::encodeSerial(cane::Message::Haptic, body, 6, bytes);
  Serial.input.insert(Serial.input.end(), bytes, bytes + n);
}
int main(int argc, char** argv) {
  try {
    setup();
    std::ofstream trace;
    if (argc > 1) trace.open(argv[1]);
    if (trace) trace << "ms,scenario,tof_fresh,imu_fresh,blind\n";
    uint8_t seq = 0;
    for (fakeTime = 0; fakeTime < 20000;) {
      uint32_t now = fakeTime;
      // Send a legacy haptic write to the sensor-only board.
      if (now % 2000 == 100) inject(seq++, 1, cane::Motors{200, 200, 200});
      loop();
      if (now == 15400) expect(!controller.tofFresh(now) && controller.blind(now), "unplugged sensor must go stale");
      if (now == 18000) expect(controller.tofFresh(now), "recovered sensor must be fresh again");
      if (trace && now % 20 == 0)
        trace << now << ',' << (now / 2500) % 8 << ',' << controller.tofFresh(now) << ',' << controller.imuFresh(now)
              << ',' << controller.blind(now) << '\n';
    }
    for (uint8_t level : pwm) expect(level == 0, "sensor unit drove an output pin");
    cane::SerialParser parser;
    uint32_t frames = 0, imus = 0, statuses = 0, acks = 0;
    int lastImuSeq = -1;
    for (uint8_t b : Serial.output)
      if (parser.add(b, 20000)) {
        if (parser.type() == cane::Message::Tof) {
          ++frames;
          expect(parser.length() == 20, "ToF exceeds default BLE MTU");
        }
        if (parser.type() == cane::Message::Imu) {
          // Sequence gaps count dropped BLE publications. Fusion runs faster.
          int s = parser.body()[0];
          expect(lastImuSeq < 0 || s == ((lastImuSeq + 1) & 255), "published IMU sequence skipped without loss");
          lastImuSeq = s;
          ++imus;
        }
        if (parser.type() == cane::Message::Status) {
          ++statuses;
          expect(parser.body()[0] == cane::kProtocolVersion, "status carries the wrong protocol version");
          expect(parser.body()[1] == 255, "absent gauge must report unknown battery");
          expect((parser.body()[2] & 0x38) == 0 && parser.body()[7] == 0, "sensor unit reported a pad");
        }
        if (parser.type() == cane::Message::Ack) ++acks;
      }
    expect(frames > 900 && imus >= 490 && statuses == 19, "sketch telemetry rate mismatch");
    expect(acks == 0, "sensor unit acknowledged a haptic command");
    expect(parser.errors() == 0, "sketch transmitted malformed serial data");
    Serial.writeSpace = 0;
    uint32_t before = fakeTime;
    uint32_t dropped = txDrops;
    for (int i = 0; i < 1000; ++i) loop();
    expect(fakeTime - before == 1000 && txDrops > dropped, "USB backpressure blocked loop");
    Serial.open = false;
    before = fakeTime;
    for (int i = 0; i < 1000; ++i) loop();
    expect(fakeTime - before == 1000, "closed USB port blocked loop");
    std::cout << "PASS: actual Nano sketch, 22 seconds, " << frames << " ToF packets, " << imus << " IMU samples, "
              << statuses << " status reports, no motor output\n";
  } catch (const std::exception& e) {
    std::cerr << e.what() << '\n';
    return 1;
  }
}
