import 'dart:math' as math;
import 'dart:typed_data';

import 'package:naedim/core/perception/detection.dart';
import 'package:naedim/core/protocol/imu_sample.dart';

import 'fakes.dart';

final tinyJpeg = Uint8List.fromList([0xff, 0xd8, 0, 0xff, 0xd9]);

class Walk {
  Walk(this.rig);
  final Rig rig;
  int _imu = 0, _tof = 0, _frame = 0;
  double heading = 0;

  bool obstacle = false;

  Future<void> sweep(
    int strokes,
    double width,
    int strokeMs, {
    bool calibrated = true,
  }) async {
    final centre = heading;
    final n = strokes * strokeMs ~/ 50;
    for (var i = 1; i <= n; i++) {
      final phase = math.pi * i * 50 / strokeMs;
      heading = centre - width / 2 * math.cos(phase) + width / 2;
      await _step(heading, gyro: 60, calibrated: calibrated);
    }
  }

  Future<void> hold(Duration span, {bool calibrated = true}) async {
    for (var t = 0; t < span.inMilliseconds; t += 50) {
      await _step(heading, gyro: 1, calibrated: calibrated);
    }
  }

  Future<void> _step(
    double h, {
    required double gyro,
    required bool calibrated,
  }) async {
    rig.now += const Duration(milliseconds: 50);
    rig.sensor.imu.add(
      ImuSample(
        seq: _imu++ & 255,
        pitchDeg: -8,
        rollDeg: 0,
        headingDeg: h % 360,
        accelG: (0, 0, 1),
        gyroDps: gyro,
        magCalibrated: calibrated,
      ),
    );
    rig.sensor.tof.add(tof(_tof++ & 255, obstacle: obstacle));
    if (_imu % 4 == 0) {
      rig.camera.frame.add(CameraFrame(seq: _frame++ & 0xffff, jpeg: tinyJpeg));
    }
    await Future<void>.delayed(Duration.zero);
    rig.engine.step();
    await Future<void>.delayed(Duration.zero);
  }
}
