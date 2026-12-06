import '../protocol/imu_sample.dart';

enum FallSignal { possibleFall, recovered }

class FallDetector {
  static const _impactG = 3.0;
  static const _stillFor = Duration(seconds: 8);
  static const _settleWindow = Duration(seconds: 3);
  static const _stillGyroDps = 4.0;
  static const _stillAccelBandG = 0.08;
  static const _movingGyroDps = 30.0;

  Duration? _lastAt;
  Duration? _impactAt;
  Duration? _stillSince;
  Duration? _movingSince;
  int _stillSamples = 0;
  int _movingSamples = 0;
  bool _down = false;

  bool get isDown => _down;

  FallSignal? add(ImuSample s, Duration now, {bool contiguous = true}) {
    final last = _lastAt;
    final valid =
        s.accelMagnitudeG.isFinite && s.gyroDps.isFinite && s.gyroDps >= 0;
    if (!valid) {
      _impactAt = null;
      _stillSince = null;
      _movingSince = null;
      _lastAt = null;
      _stillSamples = _movingSamples = 0;
      return null;
    }
    _lastAt = now;
    if (last != null &&
        (!contiguous ||
            now < last ||
            now - last > const Duration(seconds: 5))) {
      _impactAt = null;
      _stillSince = null;
      _movingSince = null;
      _stillSamples = _movingSamples = 0;
    }
    final still =
        s.gyroDps < _stillGyroDps &&
        (s.accelMagnitudeG - 1).abs() < _stillAccelBandG;

    if (_down) {
      if (s.gyroDps > _movingGyroDps) {
        _movingSince ??= now;
        _movingSamples++;
        if (_covered(
          now - _movingSince!,
          _movingSamples,
          const Duration(milliseconds: 500),
        )) {
          reset();
          return FallSignal.recovered;
        }
      } else {
        _movingSince = null;
        _movingSamples = 0;
      }
      return null;
    }

    if (s.accelMagnitudeG >= _impactG) {
      _impactAt = now;
      _stillSince = null;
      _stillSamples = 0;
      return null;
    }
    final impactAt = _impactAt;
    if (impactAt == null) return null;

    if (still) {
      if (_stillSince == null && now - impactAt > _settleWindow) {
        _impactAt = null;
        return null;
      }
      _stillSince ??= now;
      _stillSamples++;
      if (_covered(now - _stillSince!, _stillSamples, _stillFor)) {
        _down = true;
        _impactAt = null;
        _stillSince = null;
        return FallSignal.possibleFall;
      }
    } else {
      _stillSince = null;
      _stillSamples = 0;
      if (now - impactAt > _settleWindow) _impactAt = null;
    }
    return null;
  }

  bool _covered(Duration elapsed, int samples, Duration required) =>
      elapsed >= required &&
      samples * 40000 >= required.inMicroseconds &&
      samples * 40000 >= elapsed.inMicroseconds * 0.8;

  void reset() {
    _lastAt = null;
    _impactAt = null;
    _stillSince = null;
    _movingSince = null;
    _stillSamples = _movingSamples = 0;
    _down = false;
  }
}
