import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/platform/telemetry_recorder.dart';

import '../support/fakes.dart';
import '../support/walk.dart';

void main() {
  late Directory directory;
  setUp(() => directory = Directory.systemTemp.createTempSync('telemetry'));
  tearDown(() => directory.deleteSync(recursive: true));

  TelemetryRecorder recorder() => TelemetryRecorder(
    directory,
    startedAt: DateTime.fromMillisecondsSinceEpoch(1234),
  );

  List<Map<String, Object?>> events(TelemetryRecorder r, [String? type]) => [
    for (final line in r.eventFile.readAsLinesSync())
      if (jsonDecode(line) as Map<String, Object?> case final event
          when type == null || event['type'] == type)
        event,
  ];

  test('never records on the host', () {
    expect(TelemetryRecorder.onDevice(), isNull);
  });

  test('records every reading and event of a run', () async {
    final r = recorder();
    final rig = Rig(detector: ScriptedDetector(), probe: r);
    final engine = rig.engine;
    final walk = Walk(rig);
    await walk.hold(const Duration(seconds: 2));
    engine.start();
    await walk.sweep(16, 40, 600);
    await walk.sweep(6, 90, 900);
    await walk.hold(const Duration(seconds: 3));
    engine.startSweepCalibration();
    await walk.sweep(4, 40, 600);
    engine.cancelSweepCalibration();
    await r.close();

    final rows = [
      for (final line in r.imuFile.readAsLinesSync()) line.split(','),
    ];
    expect(rows.first, TelemetryRecorder.imuColumns);
    expect(rows.length - 1, engine.imuCount);
    expect(rows[1], [
      'live', '1234', '50.0', '0', '0.0', '0.0', '1.0', //
      '1.0', '-8.0', '0.0', '0.0', '1', 'live',
    ]);
    expect(rows.every((row) => row.length == rows.first.length), isTrue);

    expect(events(r, 'motion_state').first, {
      'type': 'motion_state',
      't_ms': 1250.0,
      'from': 'unknown',
      'to': 'stationary',
      'cycle_deg': null,
      'baseline_deg': null,
      'wide_threshold_deg': 100.0,
      'heading_deg': 0.0,
      'gyro_dps': 1.0,
    });
    final stroke = events(r, 'stroke').first;
    expect(stroke.keys, [
      'type', 't_ms', 'amplitude_deg', 'duration_ms', //
      'direction', 'peak_accel_g', 'valid',
    ]);
    expect(stroke['amplitude_deg'], closeTo(40, 1));
    final looks = events(r, 'look_ahead');
    expect(looks.map((e) => e['kind']), ['start', 'result']);
    expect(looks.last['detail_checked'], isFalse);
    expect(looks.last['text'], engine.lastLookAhead);
    final calibrations = events(r, 'calibration');
    expect(calibrations.first['step'], 'usual');
    expect(calibrations[1]['remaining'], 7);
    expect(calibrations.last['step'], 'cancelled');

    final snapshots = events(r, 'snapshot');
    expect(
      snapshots.map((e) => (e['t_ms']! as double) ~/ 1000).toList(),
      List.generate(snapshots.length, (second) => second),
    );
    expect(snapshots.first.keys, [
      'type', 't_ms', 'running', 'mode', 'sensor_alive', 'camera_alive', //
      'motion', 'cycle_deg', 'baseline_deg', 'wide_threshold_deg',
      'heading_deg', 'gyro_dps', 'imu_count', 'imu_gaps', 'tof_obstacles',
      'tof_drops', 'tof_ground_seen', 'detections',
      'inference_ms', 'pad_route', 'haptics',
    ]);
    // Paused telemetry represents unchecked ground.
    for (final key in [
      'tof_obstacles', 'tof_drops', 'tof_ground_seen', //
      'detections',
    ]) {
      expect(snapshots[1][key], isNull, reason: key);
      expect(snapshots[5][key], isNotNull, reason: key);
    }
  });

  test('a stalled IMU is recorded as missing', () async {
    final r = recorder();
    final rig = Rig(probe: r);
    await Walk(rig).hold(const Duration(seconds: 1));
    for (var i = 0; i < 60; i++) {
      rig.now += const Duration(milliseconds: 50);
      rig.sensor.tof.add(tof((20 + i) & 255));
      rig.engine.step();
    }
    await r.close();
    final last = events(r, 'snapshot').last;
    expect(last['sensor_alive'], isTrue);
    expect(last['motion'], 'unknown');
    expect(last['heading_deg'], isNull);
    expect(last['gyro_dps'], isNull);
  });

  test('flushes while running, and starts over on the next launch', () async {
    final first = recorder();
    final rig = Rig(probe: first);
    await Walk(rig).hold(const Duration(seconds: 2));
    await Future<void>.delayed(TelemetryRecorder.flushEvery * 2);
    expect(first.imuFile.readAsLinesSync(), hasLength(41));
    expect(first.eventFile.readAsLinesSync(), isNotEmpty);
    await first.close();

    final second = recorder();
    await second.close();
    expect(second.imuFile.readAsLinesSync(), hasLength(1));
    expect(second.eventFile.readAsStringSync(), isEmpty);
  });

  test('a folder that cannot be written does not stop guidance', () async {
    final blocked = File('${directory.path}/blocked')..createSync();
    final r = TelemetryRecorder(Directory(blocked.path));
    final rig = Rig(probe: r)..engine.start();
    await Walk(rig).hold(const Duration(seconds: 2));
    await r.close();
    expect(rig.engine.sensorAlive, isTrue);
    expect(rig.engine.imuCount, 40);
    expect(blocked.readAsStringSync(), isEmpty);
  });
}
