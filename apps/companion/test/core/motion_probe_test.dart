import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/app/controller.dart';
import 'package:naedim/core/guidance/engine.dart';
import 'package:naedim/core/guidance/probe.dart';
import 'package:naedim/core/links/links.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/core/perception/motion.dart';
import 'package:naedim/core/protocol/imu_sample.dart';

import '../support/fakes.dart';
import '../support/walk.dart';

class _Probe implements GuidanceProbe {
  bool broken = false;
  int samples = 0, steps = 0;
  final motions = <(MotionState, MotionState)>[];
  final strokes = <SweepStroke>[];
  final calibrations = <(CalibrationStep?, int?)>[];
  final looks = <String>[];

  void _check() {
    if (broken) throw StateError('broken probe');
  }

  @override
  void imu(GuidanceEngine engine, ImuSample sample, Duration at) {
    samples++;
    _check();
  }

  @override
  void motionChanged(
    GuidanceEngine engine,
    MotionState from,
    MotionState to,
    Duration at,
  ) {
    motions.add((from, to));
    _check();
  }

  @override
  void stroke(SweepStroke stroke, Duration at) {
    strokes.add(stroke);
    _check();
  }

  @override
  void calibration(SweepCalibrator? calibrator, Duration at) {
    calibrations.add((calibrator?.step, calibrator?.remaining));
    _check();
  }

  @override
  void lookAheadStarted(Duration at) {
    looks.add('start');
    _check();
  }

  @override
  void lookAheadFinished(String text, Duration at, {required bool checked}) {
    looks.add('result $checked');
    _check();
  }

  @override
  void stepped(GuidanceEngine engine, Duration at) {
    steps++;
    _check();
  }
}

void main() {
  test('motion is live and repaints while guidance is paused', () async {
    final rig = Rig();
    final engine = rig.engine;
    expect(engine.lastImu, isNull);
    expect(engine.lastStroke, isNull);
    expect(engine.sweepOffsetDeg, isNull);
    expect(engine.imuAlive, isFalse);
    expect(engine.wideThresholdDeg, 100);

    final walk = Walk(rig);
    final painted = <MotionState>{};
    engine.addListener(() => painted.add(engine.motion.state));
    await walk.hold(const Duration(seconds: 2));
    await walk.sweep(16, 40, 600);
    expect(engine.running, isFalse);
    expect(engine.motion.state, MotionState.sweeping);
    expect(engine.lastStroke!.amplitudeDeg, closeTo(40, 1));
    expect(engine.lastStroke!.valid, isTrue);
    expect(engine.lastImu!.gyroDps, 60);
    expect(engine.sweepOffsetDeg, isNotNull);
    expect(engine.baselineDeg, closeTo(40, 1));
    expect(engine.wideThresholdDeg, closeTo(60, 1.5));
    await walk.sweep(5, 90, 900);
    expect(engine.motion.state, MotionState.wideSweeping);
    expect(engine.wideThresholdDeg, closeTo(51, 0.01));
    expect(painted, MotionState.values.toSet());
    expect(engine.lookingAhead, isFalse);
    expect(rig.camera.detailRequests, isEmpty);
    expect(engine.imuCount, 40 + 16 * 12 + 5 * 18);
    expect(engine.imuGapCount, 0);
  });

  test('lost packets, a pause and a dropped link each count once', () async {
    final rig = Rig();
    final engine = rig.engine;
    var seq = 0;
    void imu() => rig.sensor.imu.add(
      ImuSample(
        seq: seq++ & 255,
        pitchDeg: -8,
        rollDeg: 0,
        headingDeg: 0,
        accelG: (0, 0, 1),
        gyroDps: 0,
      ),
    );
    imu();
    imu();
    expect(engine.imuGapCount, 0);
    seq++;
    imu();
    rig.now += const Duration(milliseconds: 450);
    imu();
    expect(engine.imuGapCount, 0);
    seq += 2;
    imu();
    expect(engine.imuGapCount, 1);
    rig.now += const Duration(milliseconds: 550);
    imu();
    expect(engine.imuGapCount, 2);
    rig.sensor.state.value = LinkState.disconnected;
    rig.sensor.state.value = LinkState.connecting;
    expect(engine.imuGapCount, 3);
    expect(engine.lastImu, isNull);
    expect(engine.imuAlive, isFalse);
    expect(engine.sweepOffsetDeg, isNull);
    expect(engine.imuCount, 6);
  });

  test(
    'a silent IMU turns motion unknown without waiting for a reading',
    () async {
      final probe = _Probe();
      final rig = Rig(probe: probe);
      final walk = Walk(rig);
      await walk.hold(const Duration(seconds: 2));
      expect(probe.motions, [(MotionState.unknown, MotionState.stationary)]);
      for (var i = 0; i < 40; i++) {
        rig.now += const Duration(milliseconds: 50);
        rig.sensor.tof.add(tof((40 + i) & 255));
        rig.engine.step();
      }
      expect(probe.motions.last, (MotionState.stationary, MotionState.unknown));
      expect(probe.motions, hasLength(2));
      expect(rig.engine.sensorAlive, isTrue);
      expect(rig.engine.imuAlive, isFalse);
      expect(rig.engine.sweepOffsetDeg, isNull);
    },
  );

  for (final broken in [false, true]) {
    test(
      'a probe sees the run${broken ? ', and cannot break it' : ''}',
      () async {
        final probe = _Probe()..broken = broken;
        final rig = Rig(detector: ScriptedDetector(), probe: probe);
        final engine = rig.engine..start();
        final walk = Walk(rig);
        await walk.sweep(16, 40, 600);
        await walk.sweep(6, 90, 900);
        expect(probe.motions.last, (
          MotionState.sweeping,
          MotionState.wideSweeping,
        ));
        expect(probe.strokes, isNotEmpty);
        expect(probe.looks.first, 'start');
        await walk.hold(const Duration(seconds: 3));
        expect(probe.looks, ['start', 'result false']);
        expect(engine.lastLookAhead, isNotNull);

        expect(engine.startSweepCalibration(), isTrue);
        await walk.sweep(4, 40, 600);
        engine.cancelSweepCalibration();
        expect(probe.calibrations.first, (CalibrationStep.usual, 8));
        expect(probe.calibrations[1], (CalibrationStep.usual, 7));
        expect(probe.calibrations.last, (null, null));
        expect(probe.samples, engine.imuCount);
        expect(probe.steps, greaterThan(100));
      },
    );
  }

  test('a failed calibration keeps the widths it measured', () {
    final c = SweepCalibrator();
    expect(c.usualDeg, isNull);
    for (var i = 0; i < 16; i++) {
      c.add(
        SweepStroke(
          endedAt: Duration.zero,
          amplitudeDeg: i < 8 ? 40 : 44,
          durationMs: 600,
          direction: 1,
          peakAccelG: 1,
          valid: true,
        ),
      );
    }
    expect(c.problem, CalibrationProblem.notWider);
    expect((c.usualDeg, c.wideDeg), (40, 44));
  });

  test('simulated readings never reach the probe', () {
    for (final demo in [true, false]) {
      final probe = _Probe();
      final controller = AppController(
        store: MemorySettingsStore(),
        services: Services(
          sensorLink: (_) => FakeSensorLink(),
          cameraLink: (_) => FakeCameraLink(),
          probe: probe,
        ),
        settings: CaneSettings(demoMode: demo),
        autoTick: false,
      );
      addTearDown(controller.dispose);
      for (var i = 0; i < 40; i++) {
        controller.tick(const Duration(milliseconds: 50));
      }
      expect(controller.sim != null, demo);
      expect(probe.steps, demo ? 0 : 40);
      expect(probe.samples, 0);
      expect(controller.engine.imuCount, demo ? greaterThan(0) : 0);
    }
  });
}
