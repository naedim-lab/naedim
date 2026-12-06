import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/guidance/engine.dart';
import '../core/guidance/probe.dart';
import '../core/perception/motion.dart';
import '../core/perception/tof_analyzer.dart';
import '../core/protocol/imu_sample.dart';

/// The files use the engine clock. Null means unmeasured.
class TelemetryRecorder implements GuidanceProbe {
  TelemetryRecorder(Directory directory, {DateTime? startedAt})
    : sessionId = (startedAt ?? DateTime.now()).millisecondsSinceEpoch,
      imuFile = File('${directory.path}/sweep-imu-live.csv'),
      eventFile = File('${directory.path}/workflow-telemetry.jsonl') {
    _imu.writeln(imuColumns.join(','));
    _timer = Timer.periodic(flushEvery, (_) => flush());
    flush();
  }

  static TelemetryRecorder? onDevice() => kDebugMode && Platform.isAndroid
      ? TelemetryRecorder(Directory('/data/data/dev.naedim.naedim/files'))
      : null;

  static const flushEvery = Duration(milliseconds: 500);
  static const _flushSamples = 20;

  static const imuColumns = [
    'participant_id',
    'session_id',
    'timestamp_ms',
    'seq',
    'ax_g',
    'ay_g',
    'az_g',
    'gyro_dps',
    'pitch_deg',
    'roll_deg',
    'heading_deg',
    'mag_calibrated',
    'label',
  ];

  final int sessionId;
  final File imuFile, eventFile;

  final _imu = StringBuffer();
  final _events = StringBuffer();
  late final Timer _timer;
  Future<void>? _writing;
  bool _started = false;
  bool _failed = false;
  int _pendingSamples = 0;
  int? _lastSnapshotSecond;

  Future<void> flush() =>
      _writing ??= _write().whenComplete(() => _writing = null);

  Future<void> close() async {
    _timer.cancel();
    await _writing;
    await flush();
  }

  Future<void> _write() async {
    if (_failed) return;
    final mode = _started ? FileMode.append : FileMode.write;
    final batches = [
      (imuFile, _imu.toString()),
      (eventFile, _events.toString()),
    ];
    _imu.clear();
    _events.clear();
    _pendingSamples = 0;
    try {
      for (final (file, text) in batches) {
        if (_started && text.isEmpty) continue;
        if (!_started) await file.parent.create(recursive: true);
        await file.writeAsString(text, mode: mode);
      }
      _started = true;
    } catch (e) {
      _failed = true;
      _timer.cancel();
      _imu.clear();
      _events.clear();
      debugPrint('Telemetry stopped: $e');
    }
  }

  void _event(String type, Duration at, Map<String, Object?> fields) {
    if (_failed) return;
    _events.writeln(jsonEncode({'type': type, 't_ms': _ms(at), ...fields}));
  }

  @override
  void imu(GuidanceEngine engine, ImuSample sample, Duration at) {
    if (_failed) return;
    final (ax, ay, az) = sample.accelG;
    _imu.writeln(
      [
        'live',
        sessionId,
        _ms(at),
        sample.seq,
        ax,
        ay,
        az,
        sample.gyroDps,
        sample.pitchDeg,
        sample.rollDeg,
        sample.headingDeg,
        sample.magCalibrated ? 1 : 0,
        'live',
      ].join(','),
    );
    if (++_pendingSamples >= _flushSamples) flush();
  }

  @override
  void motionChanged(
    GuidanceEngine engine,
    MotionState from,
    MotionState to,
    Duration at,
  ) => _event('motion_state', at, {
    'from': from.name,
    'to': to.name,
    ..._motion(engine),
  });

  @override
  void stroke(SweepStroke stroke, Duration at) => _event('stroke', at, {
    'amplitude_deg': _num(stroke.amplitudeDeg),
    'duration_ms': _num(stroke.durationMs),
    'direction': stroke.direction,
    'peak_accel_g': _num(stroke.peakAccelG),
    'valid': stroke.valid,
  });

  @override
  void calibration(SweepCalibrator? calibrator, Duration at) =>
      _event('calibration', at, {
        'step': calibrator?.step.name ?? 'cancelled',
        'remaining': calibrator?.remaining,
        'usual_deg': _num(calibrator?.usualDeg),
        'wide_deg': _num(calibrator?.wideDeg),
        'problem': calibrator?.problem?.name,
      });

  @override
  void lookAheadStarted(Duration at) => _event('look_ahead', at, {
    'kind': 'start',
    'detail_checked': null,
    'text': null,
  });

  @override
  void lookAheadFinished(String text, Duration at, {required bool checked}) =>
      _event('look_ahead', at, {
        'kind': 'result',
        'detail_checked': checked,
        'text': text,
      });

  @override
  void stepped(GuidanceEngine engine, Duration at) {
    if (at.inSeconds == _lastSnapshotSecond) return;
    _lastSnapshotSecond = at.inSeconds;
    final guiding = engine.running && engine.sensorAlive;
    final analysis = engine.tofAnalysis;
    final cells = guiding && analysis.cells.isNotEmpty ? analysis.cells : null;
    final haptics = engine.haptics;
    _event('snapshot', at, {
      'running': engine.running,
      'mode': engine.mode.name,
      'sensor_alive': engine.sensorAlive,
      'camera_alive': engine.cameraAlive,
      'motion': engine.motion.state.name,
      ..._motion(engine),
      'imu_count': engine.imuCount,
      'imu_gaps': engine.imuGapCount,
      'tof_obstacles': cells
          ?.where((k) => k == CellKind.obstacle || k == CellKind.overhead)
          .length,
      'tof_drops': cells?.where((k) => k == CellKind.dropOff).length,
      'tof_ground_seen': cells == null ? null : analysis.groundSeen,
      'detections': engine.running && engine.visionOk
          ? [
              for (final d in engine.detections)
                {
                  'label': d.label,
                  'score': _num(d.score),
                  'estimated_m': _num(engine.estimateDistanceM(d)),
                },
            ]
          : null,
      'inference_ms': engine.lastInferenceMs,
      'pad_route': engine.padRoute.name,
      'haptics': {
        'left': haptics.left,
        'center': haptics.center,
        'right': haptics.right,
        'pattern': haptics.pattern.name,
      },
    });
  }

  static Map<String, Object?> _motion(GuidanceEngine engine) {
    final imu = engine.imuAlive ? engine.lastImu : null;
    return {
      'cycle_deg': _num(engine.motion.cycleDeg),
      'baseline_deg': _num(engine.baselineDeg),
      'wide_threshold_deg': _num(engine.wideThresholdDeg),
      'heading_deg': _num(imu?.headingDeg),
      'gyro_dps': _num(imu?.gyroDps),
    };
  }

  static double _ms(Duration at) => at.inMicroseconds / 1000;

  static double? _num(double? value) => value == null || !value.isFinite
      ? null
      : (value * 100).roundToDouble() / 100;
}
