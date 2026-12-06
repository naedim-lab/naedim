import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/perception/detection.dart';
import 'package:naedim/core/perception/fall_detector.dart';
import 'package:naedim/core/perception/geometry.dart';
import 'package:naedim/core/perception/tof_analyzer.dart';
import 'package:naedim/core/protocol/imu_sample.dart';
import 'package:naedim/core/protocol/tof_frame.dart';

import '../support/fakes.dart';

ImuSample imu(int seq, {double a = 1, double gyro = 1}) => ImuSample(
  seq: seq & 255,
  pitchDeg: -8,
  rollDeg: 0,
  headingDeg: 0,
  accelG: (0, 0, a),
  gyroDps: gyro,
);

void main() {
  test('sparse consecutive samples cannot establish stillness', () {
    final fall = FallDetector();
    fall.add(imu(0, a: 4), Duration.zero);
    for (var i = 1; i < 30; i++) {
      expect(fall.add(imu(i), Duration(seconds: i)), isNull);
    }
    expect(fall.isDown, isFalse);
  });
  test('invalid evidence cancels a pending drop', () {
    final fall = FallDetector();
    fall.add(imu(0, a: 4), Duration.zero);
    fall.add(imu(1, a: double.nan), const Duration(milliseconds: 40));
    for (var i = 2; i < 300; i++) {
      expect(fall.add(imu(i), Duration(milliseconds: i * 40)), isNull);
    }
  });
  test('sparse movement cannot cancel an existing possible-fall state', () {
    final fall = FallDetector();
    fall.add(imu(0, a: 4), Duration.zero);
    for (var i = 1; i < 220; i++) {
      fall.add(imu(i), Duration(milliseconds: i * 40));
    }
    expect(fall.isDown, isTrue);
    fall.add(imu(220, gyro: 100), const Duration(milliseconds: 8800));
    expect(
      fall.add(imu(221, gyro: 100), const Duration(milliseconds: 9400)),
      isNull,
    );
    expect(fall.isDown, isTrue);
  });
  test('no fresh orientation means no geometric ground claim', () {
    final rig = Rig()..engine.start();
    rig.sensor.tof.add(tof(0));
    rig.engine.step();
    expect(rig.engine.tofAnalysis.groundSeen, isFalse);
    rig.sensor.imu.add(imu(0));
    rig.sensor.tof.add(tof(1));
    rig.engine.step();
    expect(rig.engine.tofAnalysis.groundSeen, isTrue);
    rig.now += const Duration(milliseconds: 150);
    rig.sensor.tof.add(tof(2));
    rig.engine.step();
    expect(rig.engine.tofAnalysis.groundSeen, isFalse);
    expect(rig.engine.describeScene(), isNot(contains('looks clear')));
  });
  test('ToF ignores ranges outside calibrated limit and invalid angles', () {
    final frame = TofFrame(
      seq: 0,
      cols: 8,
      rows: 8,
      zones: Uint8List.fromList(List.filled(64, 150)),
    );
    const analyzer = TofAnalyzer(geometry: CaneGeometry(tofMaxRangeM: 1));
    final result = analyzer.analyze(frame, pitchDeg: -8);
    expect(result.groundSeen, isFalse);
    expect(result.observations, isEmpty);
    expect(result.cells.every((c) => c == CellKind.unknown), isTrue);
    expect(analyzer.analyze(frame, pitchDeg: double.nan).observations, isEmpty);
  });
  test('camera rejects malformed boxes and scores before projection', () {
    const projector = CameraProjector();
    for (final d in [
      const Detection(
        label: 'person',
        score: double.nan,
        box: Rect.fromLTWH(.2, .2, .3, .3),
      ),
      const Detection(
        label: 'person',
        score: .9,
        box: Rect.fromLTRB(.8, .2, .1, .7),
      ),
      const Detection(
        label: 'person',
        score: .9,
        box: Rect.fromLTRB(double.nan, .2, .7, .8),
      ),
    ]) {
      expect(projector.project([d]), isEmpty);
    }
  });
}
