#include <Naedim.h>
#include <CaneDetail.h>
#include <iostream>
#include <limits>
#include <random>
#include <stdexcept>
#include <string>
#include <vector>

using namespace cane;
int checks = 0;
#define CHECK(expr)                                                                                            \
  do {                                                                                                         \
    ++checks;                                                                                                  \
    if (!(expr)) throw std::runtime_error(std::string(__FILE__) + ":" + std::to_string(__LINE__) + " " #expr); \
  } while (0)
void near(float actual, float expected, float tolerance = .1f) { CHECK(fabsf(actual - expected) < tolerance); }
TofFrame scene(uint32_t now, uint8_t col = 0, uint8_t distance = 0) {
  TofFrame f;
  f.capturedAt = now;
  // Use enough valid above-horizon returns to keep ToF active.
  for (int i = 0; i < 8; ++i) f.zones[i] = 150;
  if (distance) f.zones[16 + col] = f.zones[17 + col] = distance;
  return f;
}
bool command(Controller& c, uint32_t now, uint8_t seq, uint8_t pattern = 1, uint8_t ttl = 60,
             Motors m = Motors{80, 90, 100}, Source source = Source::Ble) {
  uint8_t p[] = {m.left, m.center, m.right, pattern, ttl, seq};
  return c.onCommand(p, 6, source, now);
}
TofFrame groundPlane() {
  TofFrame ground;
  for (uint8_t row = 0; row < 8; ++row)
    for (uint8_t col = 0; col < 8; ++col) {
      float az = ((col + .5f) / 8 - .5f) * 45 / kDeg;
      float el = (.5f - (row + .5f) / 8) * 45 / kDeg;
      float z = cosf(az) * cosf(el) * sinf(-8 / kDeg) + sinf(el) * cosf(-8 / kDeg);
      float mm = z < -.02f ? 850 / -z : 0;
      ground.zones[row * 8 + col] = mm > 0 && mm <= 5080 ? encodeDistance(static_cast<int16_t>(mm), 5, 1) : 0;
    }
  return ground;
}
void protocol() {
  CHECK(encodeDistance(800, 5, 1) == 40);
  CHECK(encodeDistance(1, 5, 1) == 1);
  CHECK(encodeDistance(5080, 5, 1) == 254);
  CHECK(encodeDistance(6000, 5, 1) == 255);
  CHECK(encodeDistance(-1, 5, 1) == 255);
  CHECK(encodeDistance(500, 6, 1) == 255);
  CHECK(encodeDistance(500, 9, 1) == 255);
  CHECK(encodeDistance(500, 5, 0) == 0);
  TofFrame f;
  f.seq = 255;
  f.capturedAt = 100;
  for (uint8_t i = 0; i < 64; ++i) f.zones[i] = i;
  for (uint8_t i = 0; i < 4; ++i) {
    uint8_t p[20];
    encodeTofPacket(f, i, 400, p);
    CHECK(p[0] == 255 && p[1] == 0x77 && p[2] == i * 2 && p[3] == 255);
    for (uint8_t j = 0; j < 16; ++j) CHECK(p[j + 4] == i * 16 + j);
  }
  ImuSample s;
  s.seq = 42;
  s.pitchDeg = -8;
  s.rollDeg = 1.25;
  s.headingDeg = 359.999f;
  s.accel = Vec3{-.1f, .2f, 1};
  s.gyroDps = 12.3;
  uint8_t imu[16];
  encodeImu(s, imu);
  const uint8_t expected[] = {42, 0, 224, 252, 125, 0, 0, 0, 156, 255, 200, 0, 232, 3, 123, 0};
  for (size_t i = 0; i < 16; ++i) CHECK(imu[i] == expected[i]);
  s.pitchDeg = 9999;
  s.rollDeg = -9999;
  s.gyroDps = 99999;
  encodeImu(s, imu);
  CHECK(imu[2] == 255 && imu[3] == 127 && imu[4] == 0 && imu[5] == 128);
  CHECK(imu[14] == 255 && imu[15] == 255);
  Status status;
  status.uptimeSeconds = 0x12345678;
  uint8_t p[12];
  encodeStatus(status, p);
  CHECK(p[0] == 3 && p[1] == 255 && p[2] == 0 && p[8] == 0x78 && p[11] == 0x12);
  status.hapticSupervised = true;
  encodeStatus(status, p);
  CHECK(p[2] == 32);
  status.hapticOk = true;
  encodeStatus(status, p);
  CHECK(p[2] == 40);
  uint8_t ack[2];
  const uint8_t acked[] = {0, 0, 9, 1, 60, 77};
  encodeAck(acked, 6, true, ack);
  CHECK(ack[0] == 77 && ack[1] == 1);
  encodeAck(acked, 3, false, ack);
  CHECK(ack[0] == 0 && ack[1] == 0);
  Command decoded;
  uint8_t cmd[] = {1, 2, 3, 6, 255, 255};
  CHECK(decodeCommand(cmd, 6, decoded) && decoded.ttlMs == 2550);
  CHECK(!decodeCommand(cmd, 5, decoded));
  cmd[3] = 7;
  CHECK(!decodeCommand(cmd, 6, decoded));
  cmd[3] = 1;
  cmd[4] = 0;
  CHECK(!decodeCommand(cmd, 6, decoded));
  cmd[3] = 0;
  CHECK(decodeCommand(cmd, 6, decoded));
  for (uint8_t pattern : {uint8_t(4), uint8_t(6)}) {
    uint8_t emergency[] = {80, 0, 120, pattern, 60, 4};
    CHECK(decodeCommand(emergency, 6, decoded));
    CHECK(decoded.motors.left == 120 && decoded.motors.center == 120 && decoded.motors.right == 120);
  }
}
void leases() {
  Controller c(false);
  CHECK(command(c, 1000, 254));
  CHECK(c.step(1100).right == 100);
  CHECK(!command(c, 1100, 254));
  CHECK(!command(c, 1100, 253));
  CHECK(!command(c, 1100, 255, 1, 60, Motors{1, 1, 1}, Source::Usb));
  CHECK(command(c, 1200, 255));
  CHECK(command(c, 1400, 0));
  CHECK(c.phoneFresh(1999));
  CHECK(!c.phoneFresh(2000));
  CHECK(c.step(2000).right == 0);
  CHECK(command(c, 2000, 88, 1, 60, Motors{1, 2, 3}, Source::Usb));
  c.disconnect(Source::Ble);
  CHECK(c.phoneFresh(2001));
  c.disconnect(Source::Usb);
  CHECK(!c.phoneFresh(2001));
  CHECK(command(c, 2100, 55));
  CHECK(command(c, 2101, 56, 0, 0, Motors{}));
  CHECK(!c.phoneFresh(2102));
  CHECK(c.lastSeq() == 56);
  for (uint32_t now = 3000; now < 6000; now += 10) {
    const Motors m = c.step(now);
    CHECK(!m.left && !m.center && !m.right);
  }
  Controller wrap(false);
  CHECK(command(wrap, 0xffffff00, 9));
  CHECK(wrap.phoneFresh(0x100));
  CHECK(!wrap.phoneFresh(0x158));
  CHECK(wrap.step(0x180).right == 0);
  Uptime uptime;
  CHECK(uptime.seconds(0xfffffff0) == 4294967);
  CHECK(uptime.seconds(0x400) == 4294968);
}
void tofEvidence() {
  Controller c;
  CHECK(c.blind(1000));
  c.onTof(scene(1000, 3, 15));
  CHECK(!c.blind(1000));
  TofFrame invalid;
  invalid.capturedAt = 1000;
  for (uint8_t& z : invalid.zones) z = 255;
  c.onTof(invalid);
  CHECK(c.blind(1000));
  TofFrame empty;
  empty.capturedAt = 1000;
  c.onTof(empty);
  CHECK(c.blind(1000));
  TofFrame three = empty;
  three.zones[0] = three.zones[1] = three.zones[2] = 50;
  c.onTof(three);
  CHECK(c.blind(1000));
  three.zones[3] = 50;
  c.onTof(three);
  CHECK(!c.blind(1000));
  ImuSample imu;
  imu.capturedAt = 1000;
  c.onImu(imu);
  CHECK(c.tofFresh(1299));
  CHECK(!c.tofFresh(1300));
  CHECK(c.blind(1300));
  CHECK(!c.imuFresh(1200));
  auto health = c.status(1501, 1, 255, false, false, 15);
  CHECK(!health.sensorOk && !health.imuOk && !health.hapticOk);
}
void patterns() {
  CHECK(patternOn(Pattern::Alarm, 99999));
  CHECK(patternOn(Pattern::Tick, 99));
  CHECK(!patternOn(Pattern::Tick, 100));
  CHECK(patternOn(Pattern::SlowPulse, 249));
  CHECK(!patternOn(Pattern::SlowPulse, 250));
  CHECK(patternOn(Pattern::SlowPulse, 600));
  CHECK(patternOn(Pattern::FastPulse, 149));
  CHECK(!patternOn(Pattern::FastPulse, 150));
  CHECK(patternOn(Pattern::FastPulse, 250));
  CHECK(patternOn(Pattern::Sos, 0));
  CHECK(!patternOn(Pattern::Sos, 100));
  CHECK(patternOn(Pattern::Sos, 600));
  CHECK(patternOn(Pattern::Sos, 899));
  CHECK(!patternOn(Pattern::Sos, 900));
  CHECK(!patternOn(Pattern::Sos, 2500));
  Controller c(false);
  CHECK(command(c, 1000, 1, 3, 60));
  CHECK(c.step(1149).right == 100);
  CHECK(c.step(1150).right == 0);
  CHECK(command(c, 1160, 2, 3, 60));
  CHECK(c.step(1161).right == 0);
  CHECK(c.step(1250).right == 100);
  CHECK(command(c, 1250, 3, 5, 60));
  CHECK(c.step(1251).right == 100);
  CHECK(command(c, 1330, 4, 5, 60));
  CHECK(c.step(1350).right == 0);
}
void fusion() {
  Orientation orientation;
  ImuSample s;
  MagCalibration cal;
  CHECK(orientation.update(Vec3{0, 0, 1}, Vec3{}, nullptr, cal, 1000, s));
  near(s.pitchDeg, 0);
  near(s.rollDeg, 0);
  CHECK(!s.magCalibrated);
  Orientation tilted;
  float p = -25 / kDeg, r = 15 / kDeg;
  Vec3 a{-sinf(r) * cosf(p), sinf(p), cosf(r) * cosf(p)};
  CHECK(tilted.update(a, Vec3{}, nullptr, cal, 1000, s));
  near(s.pitchDeg, -25);
  near(s.rollDeg, 15);
  for (uint32_t now = 1010; now < 5000; now += 10) CHECK(tilted.update(a, Vec3{}, nullptr, cal, now, s));
  near(s.pitchDeg, -25);
  near(s.rollDeg, 15);
  // Positive roll lowers the cane's right side.
  Orientation spin;
  CHECK(spin.update(Vec3{0, 0, 1}, Vec3{}, nullptr, cal, 1000, s));
  for (uint32_t now = 1010; now <= 2000; now += 10) {
    float angle = (now - 1000) * .03f / kDeg;
    CHECK(spin.update(Vec3{-sinf(angle), 0, cosf(angle)}, Vec3{0, 30, 0}, nullptr, cal, now, s));
  }
  near(s.rollDeg, 30, .7f);
  // Clockwise rotation decreases relative heading.
  Orientation yaw;
  CHECK(yaw.update(Vec3{0, 0, 1}, Vec3{}, nullptr, cal, 1000, s));
  for (uint32_t now = 1010; now <= 2000; now += 10)
    CHECK(yaw.update(Vec3{0, 0, 1}, Vec3{0, 0, -90}, nullptr, cal, now, s));
  near(s.headingDeg, 90, .1f);
  CHECK(!yaw.update(Vec3{NAN, 0, 1}, Vec3{}, nullptr, cal, 2010, s));
  CHECK(yaw.update(Vec3{0, 0, 1}, Vec3{}, nullptr, cal, 5000, s));
  near(s.headingDeg, 0);
  Orientation falling;
  CHECK(!falling.update(Vec3{}, Vec3{}, nullptr, cal, 1000, s));
  CHECK(!falling.update(Vec3{0, 0, 3}, Vec3{}, nullptr, cal, 1001, s));
  cal.enabled = true;
  Vec3 north{0, 40, 0}, east{-40, 0, 0}, interference{0, 300, 0}, broken{NAN, 0, 0};
  CHECK(orientation.update(Vec3{0, 0, 1}, Vec3{}, &north, cal, 1010, s));
  CHECK(s.magCalibrated);
  near(s.headingDeg, 0);
  CHECK(orientation.update(Vec3{0, 0, 1}, Vec3{}, &east, cal, 1020, s));
  near(s.headingDeg, 90);
  CHECK(orientation.update(Vec3{0, 0, 1}, Vec3{}, &interference, cal, 1030, s));
  CHECK(!s.magCalibrated);
  CHECK(orientation.update(Vec3{0, 0, 1}, Vec3{}, &broken, cal, 1040, s));
  CHECK(!s.magCalibrated);
}
void framing() {
  uint8_t body[] = {0xAA, 0x55, 3, 1, 60, 7}, packet[26];
  size_t length = encodeSerial(Message::Haptic, body, 6, packet);
  CHECK(length == 12);
  uint16_t crc = 0xffff;
  for (char c : std::string("123456789")) crc = crcByte(crc, c);
  CHECK(crc == 0x29B1);
  SerialParser parser;
  for (size_t i = 0; i < length; ++i) CHECK(parser.add(packet[i], 1000) == (i == length - 1));
  CHECK(parser.type() == Message::Haptic && parser.length() == 6 && parser.body()[5] == 7);
  for (size_t corrupt = 0; corrupt < length; ++corrupt) {
    SerialParser bad;
    bool accepted = false;
    for (size_t i = 0; i < length; ++i) accepted |= bad.add(packet[i] ^ (i == corrupt ? 1 : 0), 1000);
    CHECK(!accepted);
  }
  SerialParser timeout;
  CHECK(!timeout.add(0xAA, 100));
  CHECK(!timeout.add(0x55, 101));
  for (size_t i = 0; i < length; ++i) CHECK(timeout.add(packet[i], 500) == (i == length - 1));
  std::mt19937 random(7);
  SerialParser fuzz;
  for (uint32_t i = 0; i < 100000; ++i) fuzz.add(random() & 255, i);
  bool got = false;
  for (size_t i = 0; i < length; ++i) got |= fuzz.add(packet[i], 101000);
  CHECK(got);
}
void randomLeases() {
  std::mt19937 random(21);
  Controller c(false);
  uint32_t now = 0xfffff000;
  for (int i = 0; i < 10000; ++i) {
    now += 3000;
    uint8_t seq = random() & 255, ttl = 1 + (random() % 255);
    CHECK(command(c, now, seq, 1, ttl, Motors{11, 22, 33}));
    CHECK(c.phoneFresh(now + ttl * 10 - 1));
    CHECK(!c.phoneFresh(now + ttl * 10));
    CHECK(!command(c, now + 1, seq, 1, ttl));
    CHECK(!c.phoneFresh(now + ttl * 10));
  }
}
void fixtures() {
  TofFrame f;
  f.seq = 42;
  f.capturedAt = 990;
  for (uint8_t i = 0; i < 64; ++i) f.zones[i] = i == 0 ? 0 : i == 1 ? 255 : 50 + i;
  auto array = [](const uint8_t* p, size_t n) {
    std::cout << "[";
    for (size_t i = 0; i < n; ++i) std::cout << (i ? "," : "") << int(p[i]);
    std::cout << "]";
  };
  std::cout << "{\"tof\":[";
  for (uint8_t i = 0; i < 4; ++i) {
    uint8_t p[20];
    encodeTofPacket(f, i, 1000, p);
    if (i) std::cout << ",";
    array(p, 20);
  }
  ImuSample s;
  s.seq = 42;
  s.pitchDeg = -8;
  s.rollDeg = 1.25;
  s.headingDeg = 123.45;
  s.accel = Vec3{-.1f, .2f, 1};
  s.gyroDps = 12.3;
  s.magCalibrated = true;
  uint8_t imu[16];
  encodeImu(s, imu);
  std::cout << "],\"imu\":";
  array(imu, 16);
  Status health;
  health.battery = 84;
  health.sensorOk = health.imuOk = health.phoneOwnsPad = true;
  health.rateHz = 15;
  health.lastHapticSeq = 200;
  health.uptimeSeconds = 12345;
  uint8_t status[12];
  encodeStatus(health, status);
  std::cout << ",\"status\":";
  array(status, 12);
  const uint8_t command[] = {10, 20, 30, 3, 60, 200};
  uint8_t ack[2];
  encodeAck(command, 6, true, ack);
  std::cout << ",\"ack\":";
  array(ack, 2);
  std::cout << ",\"haptic\":[10,20,30,3,60,200],\"groundTof\":[";
  TofFrame ground = groundPlane();
  ground.seq = 43;
  ground.capturedAt = 1000;
  for (uint8_t i = 0; i < 4; ++i) {
    uint8_t p[20];
    encodeTofPacket(ground, i, 1000, p);
    if (i) std::cout << ",";
    array(p, 20);
  }
  std::cout << "]}\n";
}
void detailCapture() {
  using A = DetailCapture::Action;
  DetailCapture d;
  CHECK(!d.active() && d.poll(0) == A::None && !d.take(800, 0));
  CHECK(d.request(7, 100) && d.active() && d.id() == 7);
  CHECK(!d.request(8, 100));
  CHECK(d.poll(110) == A::SwitchUp && d.poll(120) == A::None);
  CHECK(!d.take(320, 130));
  CHECK(!d.take(800, 105));
  CHECK(d.take(800, 200) && !d.take(800, 210));
  CHECK(d.poll(220) == A::SwitchDown && !d.active() && !d.failed());
  CHECK(!d.request(9, 220 + DetailCapture::kMinIntervalMs - 1));
  CHECK(d.request(9, 220 + DetailCapture::kMinIntervalMs));
  uint32_t t = 220 + DetailCapture::kMinIntervalMs;
  CHECK(d.poll(t) == A::SwitchUp);
  CHECK(d.poll(t + DetailCapture::kTimeoutMs) == A::None);
  CHECK(d.poll(t + DetailCapture::kTimeoutMs + 1) == A::SwitchDown && d.failed() && !d.active());
  CHECK(!d.take(800, t + DetailCapture::kTimeoutMs + 2));
  DetailCapture w;
  CHECK(w.request(1, 0xFFFFFF00u) && w.poll(0xFFFFFF00u) == A::SwitchUp);
  CHECK(w.take(800, 0x10u) && w.poll(0x20u) == A::SwitchDown);
}
int main(int argc, char** argv) {
  if (argc > 1 && std::string(argv[1]) == "--fixtures") {
    fixtures();
    return 0;
  }
  try {
    protocol();
    leases();
    tofEvidence();
    patterns();
    fusion();
    framing();
    randomLeases();
    detailCapture();
  } catch (const std::exception& e) {
    std::cerr << e.what() << "\n";
    return 1;
  }
  std::cout << "PASS: " << checks << " assertions; 100000 malformed serial bytes; 10000 randomized leases\n";
}
