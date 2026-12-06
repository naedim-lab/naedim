#pragma once
#include <stdint.h>
#include <stddef.h>
#include <vector>
#include <deque>
#include <algorithm>
constexpr int OUTPUT = 1, INPUT_PULLUP = 2, HIGH = 1, LOW = 0;
inline uint32_t fakeTime = 0;
inline uint8_t pwm[32] = {};
inline uint32_t millis() { return fakeTime; }
inline void delay(uint32_t ms) { fakeTime += ms; }
inline void pinMode(int, int) {}
inline void analogWriteResolution(int) {}
inline void analogReadResolution(int) {}
inline void analogWrite(int pin, int value) { pwm[pin] = value; }
inline int analogRead(int) { return 2048; }
inline int digitalRead(int) { return HIGH; }
struct FakeSerial {
  std::vector<uint8_t> output;
  std::deque<uint8_t> input;
  int writeSpace = 128;
  bool open = true;
  void begin(int) {}
  operator bool() const { return open; }
  int available() const { return static_cast<int>(input.size()); }
  int read() {
    int b = input.front();
    input.pop_front();
    return b;
  }
  int availableForWrite() const { return writeSpace; }
  size_t write(const uint8_t* bytes, size_t n) {
    output.insert(output.end(), bytes, bytes + n);
    return n;
  }
};
inline FakeSerial Serial;
