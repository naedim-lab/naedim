import 'dart:math' as math;

import '../model/settings.dart';
import '../protocol/imu_sample.dart';

/// The Python replay in tools/perception/sweep.py shares the fixture in contracts/motion/sweep_parity.json.
enum MotionState { unknown, stationary, moving, sweeping, wideSweeping }

class SweepConfig {
  const SweepConfig({
    this.reversalDeg = 8,
    this.minStrokeDeg = 15,
    this.minStrokeMs = 250,
    this.maxStrokeMs = 2500,
    this.maxGapMs = 500,
    this.maxLostSamples = 1,
    this.baselineStrokes = 30,
    this.minBaselineStrokes = 6,
    this.minBaselineDeg = 20,
    this.maxBaselineDeg = 90,
    this.wideRatio = 1.5,
    this.wideExtraDeg = 15,
    this.wideAbsoluteDeg = 100,
    this.stayWideFraction = 0.85,
    this.enterWideCycles = 2,
    this.exitWideCycles = 2,
    this.stillGyroDps = 4,
    this.stillAccelBandG = 0.08,
    this.stillSamples = 25,
    this.warmupSamples = 25,
  });

  final double reversalDeg;

  final double minStrokeDeg, minStrokeMs, maxStrokeMs;

  final double maxGapMs;

  final int maxLostSamples;

  final int baselineStrokes, minBaselineStrokes;
  final double minBaselineDeg, maxBaselineDeg;

  final double wideRatio, wideExtraDeg, wideAbsoluteDeg;

  final double stayWideFraction;

  final int enterWideCycles, exitWideCycles;

  final double stillGyroDps, stillAccelBandG;
  final int stillSamples;

  final int warmupSamples;

  Map<String, num> toJson() => {
    'reversal_deg': reversalDeg,
    'min_stroke_deg': minStrokeDeg,
    'min_stroke_ms': minStrokeMs,
    'max_stroke_ms': maxStrokeMs,
    'max_gap_ms': maxGapMs,
    'max_lost_samples': maxLostSamples,
    'baseline_strokes': baselineStrokes,
    'min_baseline_strokes': minBaselineStrokes,
    'min_baseline_deg': minBaselineDeg,
    'max_baseline_deg': maxBaselineDeg,
    'wide_ratio': wideRatio,
    'wide_extra_deg': wideExtraDeg,
    'wide_absolute_deg': wideAbsoluteDeg,
    'stay_wide_fraction': stayWideFraction,
    'enter_wide_cycles': enterWideCycles,
    'exit_wide_cycles': exitWideCycles,
    'still_gyro_dps': stillGyroDps,
    'still_accel_band_g': stillAccelBandG,
    'still_samples': stillSamples,
    'warmup_samples': warmupSamples,
  };
}

class SweepStroke {
  const SweepStroke({
    required this.endedAt,
    required this.amplitudeDeg,
    required this.durationMs,
    required this.direction,
    required this.peakAccelG,
    required this.valid,
  });

  final Duration endedAt;
  final double amplitudeDeg;
  final double durationMs;

  final int direction;

  final double peakAccelG;

  final bool valid;
}

class MotionEstimate {
  const MotionEstimate(this.state, {this.cycleDeg, this.baselineDeg});
  static const unknown = MotionEstimate(MotionState.unknown);

  final MotionState state;

  final double? cycleDeg;

  final double? baselineDeg;

  String get label => state.name;

  bool get uncertain => state == MotionState.wideSweeping;
}

class MotionAnalyzer {
  MotionAnalyzer({this.config = const SweepConfig()});
  final SweepConfig config;

  final _widths = <double>[];
  final _strokes = <SweepStroke>[];
  SweepCalibration? _calibration;

  Duration? _lastAt;
  int? _lastSeq;
  bool? _lastCalibrated;
  double? _lastHeading;
  int _samples = 0;
  int _still = 0;

  double _yaw = 0;
  int _dir = 0;
  (double, Duration)? _hi, _lo, _ext, _turn;
  bool _turnIsReal = false;
  double _peakAccel = 0;

  double? _prevWidth;
  int _wideRun = 0, _normalRun = 0;
  bool _sweeping = false, _wide = false;
  double? _cycle;
  MotionState _state = MotionState.unknown;
  Duration? _stateAt;
  int _breaks = 0;

  int get breaks => _breaks;

  List<SweepStroke> get strokes => List.unmodifiable(_strokes);

  double? get baselineDeg {
    if (_widths.length < config.minBaselineStrokes) return null;
    final sorted = [..._widths]..sort();
    final n = sorted.length;
    final median = n.isOdd
        ? sorted[n ~/ 2]
        : (sorted[n ~/ 2 - 1] + sorted[n ~/ 2]) / 2;
    return median.clamp(config.minBaselineDeg, config.maxBaselineDeg);
  }

  SweepCalibration? get calibration => _calibration;
  set calibration(SweepCalibration? value) {
    _calibration = value;
    _widths.clear();
    _seed();
  }

  void _seed() {
    final c = _calibration;
    if (c == null) return;
    _widths.addAll(List.filled(config.minBaselineStrokes, c.usualDeg));
  }

  double wideThresholdDeg({bool staying = false}) {
    final base = baselineDeg;
    final ratio = _calibration?.wideRatio;
    final threshold = base == null
        ? config.wideAbsoluteDeg
        : math.min(
            config.wideAbsoluteDeg,
            ratio != null
                ? base * ratio
                : math.max(base * config.wideRatio, base + config.wideExtraDeg),
          );
    return staying ? threshold * config.stayWideFraction : threshold;
  }

  MotionEstimate currentAt(Duration now) {
    final at = _stateAt;
    if (at == null ||
        now < at ||
        (now - at).inMicroseconds > config.maxGapMs * 1000) {
      return MotionEstimate.unknown;
    }
    return MotionEstimate(_state, cycleDeg: _cycle, baselineDeg: baselineDeg);
  }

  SweepStroke? add(ImuSample sample, Duration now) {
    final a = sample.accelMagnitudeG;
    if (!a.isFinite ||
        !sample.gyroDps.isFinite ||
        sample.gyroDps < 0 ||
        !sample.headingDeg.isFinite) {
      _break();
      return null;
    }
    final last = _lastAt;
    if (last != null) {
      final lost = ((sample.seq - _lastSeq!) & 255) - 1;
      if (now < last ||
          (now - last).inMicroseconds > config.maxGapMs * 1000 ||
          lost < 0 ||
          lost > config.maxLostSamples ||
          sample.magCalibrated != _lastCalibrated) {
        _break();
      }
    }
    final heading = _lastHeading;
    _yaw = heading == null ? 0 : _yaw + _wrap(sample.headingDeg - heading);
    _lastHeading = sample.headingDeg;
    _lastAt = now;
    _lastSeq = sample.seq;
    _lastCalibrated = sample.magCalibrated;
    _samples++;
    _peakAccel = math.max(_peakAccel, a);

    final still =
        sample.gyroDps < config.stillGyroDps &&
        (a - 1).abs() < config.stillAccelBandG;
    _still = still ? _still + 1 : 0;

    final stroke = _track(now);
    if (stroke != null) _classify(stroke);

    final turn = _turn;
    if (_sweeping &&
        (turn == null ||
            (now - turn.$2).inMicroseconds > config.maxStrokeMs * 1000)) {
      _endSweep();
    }
    if (_still >= config.stillSamples) {
      _endSweep();
      _state = MotionState.stationary;
    } else if (_sweeping) {
      _state = _wide ? MotionState.wideSweeping : MotionState.sweeping;
    } else {
      _state = _samples >= config.warmupSamples
          ? MotionState.moving
          : MotionState.unknown;
    }
    _stateAt = now;
    return stroke;
  }

  SweepStroke? _track(Duration now) {
    final here = (_yaw, now);
    if (_dir == 0) {
      final hi = _hi ??= here, lo = _lo ??= here;
      if (_yaw - lo.$1 >= config.reversalDeg) {
        _dir = 1;
        _turn = lo;
        _ext = here;
      } else if (hi.$1 - _yaw >= config.reversalDeg) {
        _dir = -1;
        _turn = hi;
        _ext = here;
      } else {
        if (_yaw > hi.$1) _hi = here;
        if (_yaw < lo.$1) _lo = here;
      }
      return null;
    }
    final ext = _ext!;
    if ((_yaw - ext.$1) * _dir >= 0) {
      _ext = here;
      return null;
    }
    if ((ext.$1 - _yaw) * _dir < config.reversalDeg) return null;
    final from = _turn!;
    final width = (ext.$1 - from.$1).abs();
    final ms = (ext.$2 - from.$2).inMicroseconds / 1000;
    final stroke = SweepStroke(
      endedAt: ext.$2,
      amplitudeDeg: width,
      durationMs: ms,
      direction: _dir,
      peakAccelG: _peakAccel,
      valid:
          width >= config.minStrokeDeg &&
          ms >= config.minStrokeMs &&
          ms <= config.maxStrokeMs,
    );
    final real = _turnIsReal;
    _turnIsReal = true;
    _turn = ext;
    _ext = here;
    _dir = -_dir;
    _peakAccel = 0;
    if (!real) return null;
    _strokes.add(stroke);
    if (_strokes.length > 16) _strokes.removeAt(0);
    return stroke;
  }

  void _classify(SweepStroke stroke) {
    if (!stroke.valid) {
      _endSweep();
      return;
    }
    final previous = _prevWidth;
    final threshold = wideThresholdDeg(staying: _wide);
    _prevWidth = stroke.amplitudeDeg;
    if (previous == null) return;
    if (!_sweeping) _learn(previous);
    _learn(stroke.amplitudeDeg);
    final cycle = (previous + stroke.amplitudeDeg) / 2;
    _cycle = cycle;
    if (cycle >= threshold) {
      _wideRun++;
      _normalRun = 0;
    } else {
      _normalRun++;
      _wideRun = 0;
    }
    _sweeping = true;
    if (_wide && _normalRun >= config.exitWideCycles) _wide = false;
    if (!_wide && _wideRun >= config.enterWideCycles) _wide = true;
  }

  void _learn(double width) {
    _widths.add(width);
    if (_widths.length > config.baselineStrokes) _widths.removeAt(0);
  }

  void _endSweep() {
    _sweeping = false;
    _wide = false;
    _prevWidth = null;
    _cycle = null;
    _wideRun = _normalRun = 0;
  }

  void _break() {
    if (_lastAt != null) _breaks++;
    _endSweep();
    _lastAt = null;
    _lastSeq = null;
    _lastCalibrated = null;
    _lastHeading = null;
    _samples = 0;
    _still = 0;
    _yaw = 0;
    _dir = 0;
    _hi = _lo = _ext = _turn = null;
    _turnIsReal = false;
    _peakAccel = 0;
    _strokes.clear();
    _state = MotionState.unknown;
    _stateAt = null;
  }

  void reset() {
    _break();
    _widths.clear();
    _seed();
  }
}

enum CalibrationStep { usual, wide, done, failed }

enum CalibrationProblem { tooFewStrokes, notWider }

class SweepCalibrator {
  SweepCalibrator({this.strokesNeeded = 8, this.minRatio = 1.3});

  final int strokesNeeded;

  final double minRatio;

  final usual = <double>[];
  final wide = <double>[];
  CalibrationStep _step = CalibrationStep.usual;
  CalibrationProblem? _problem;
  SweepCalibration? _result;

  CalibrationStep get step => _step;
  CalibrationProblem? get problem => _problem;
  SweepCalibration? get result => _result;

  double? get usualDeg => usual.isEmpty ? null : _median(usual);
  double? get wideDeg => wide.isEmpty ? null : _median(wide);

  int get remaining => switch (_step) {
    CalibrationStep.usual => strokesNeeded - usual.length,
    CalibrationStep.wide => strokesNeeded - wide.length,
    _ => 0,
  };

  bool add(SweepStroke stroke) {
    if (!stroke.valid) return false;
    switch (_step) {
      case CalibrationStep.usual:
        usual.add(stroke.amplitudeDeg);
        if (usual.length < strokesNeeded) return false;
        _step = CalibrationStep.wide;
        return true;
      case CalibrationStep.wide:
        wide.add(stroke.amplitudeDeg);
        if (wide.length < strokesNeeded) return false;
        final u = _median(usual), w = _median(wide);
        if (w < u * minRatio) {
          _fail(CalibrationProblem.notWider);
        } else {
          _result = SweepCalibration(usualDeg: u, wideDeg: w);
          _step = CalibrationStep.done;
        }
        return true;
      case CalibrationStep.done:
      case CalibrationStep.failed:
        return false;
    }
  }

  void timeOut() {
    if (_step == CalibrationStep.usual || _step == CalibrationStep.wide) {
      _fail(CalibrationProblem.tooFewStrokes);
    }
  }

  void _fail(CalibrationProblem problem) {
    _problem = problem;
    _step = CalibrationStep.failed;
  }

  static double _median(List<double> values) {
    final sorted = [...values]..sort();
    final n = sorted.length;
    return n.isOdd ? sorted[n ~/ 2] : (sorted[n ~/ 2 - 1] + sorted[n ~/ 2]) / 2;
  }
}

double _wrap(double deg) => (deg + 540) % 360 - 180;
