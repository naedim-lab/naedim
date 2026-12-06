import 'dart:async';
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/guidance/engine.dart';
import 'package:naedim/core/guidance/probe.dart';
import 'package:naedim/core/links/links.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/core/perception/detection.dart';
import 'package:naedim/core/perception/geometry.dart';
import 'package:naedim/core/protocol/haptic_command.dart' as hc;
import 'package:naedim/core/protocol/imu_sample.dart';
import 'package:naedim/core/protocol/tof_frame.dart';
import 'package:naedim/core/protocol/unit_status.dart';
import 'package:naedim/core/sim/sim_world.dart';

import 'harness.dart';

SimScenario scene(
  List<SimObject> objects, {
  List<SimDropOff> drops = const [],
}) => SimScenario(
  id: 't',
  length: 200,
  objects: () => [for (final o in objects) o.clone()],
  dropOffs: drops,
);

class _FakeLink {
  final state = ValueNotifier(LinkState.connected);
  final status = ValueNotifier<UnitStatus?>(null);
  final error = ValueNotifier<String?>(null);
  Future<void> connect() async {}
  Future<void> disconnect() async {}
}

class FakeSensorLink extends _FakeLink implements SensorLink {
  final tof = StreamController<TofFrame>.broadcast(sync: true);
  final imu = StreamController<ImuSample>.broadcast(sync: true);

  @override
  String get displayName => 'Sensor unit';
  @override
  Stream<TofFrame> get tofFrames => tof.stream;
  @override
  Stream<ImuSample> get imuSamples => imu.stream;
  @override
  void dispose() {
    tof.close();
    imu.close();
  }
}

class FakeCameraLink extends _FakeLink implements CameraLink {
  final frame = StreamController<CameraFrame>.broadcast(sync: true);
  final detail = StreamController<DetailFrame>.broadcast(sync: true);
  final acks = StreamController<hc.HapticAck>.broadcast(sync: true);
  @override
  Stream<hc.HapticAck> get hapticAcks => acks.stream;
  @override
  Future<bool> sendHaptics(hc.HapticCommand command) async {
    acks.add(hc.HapticAck(seq: command.seq, accepted: true));
    return true;
  }

  final detailRequests = <int>[];
  bool acceptsDetail = true;
  @override
  String get displayName => 'Camera unit';
  @override
  Stream<CameraFrame> get frames => frame.stream;
  @override
  Stream<DetailFrame> get details => detail.stream;
  @override
  Future<bool> requestDetail(int id) async {
    detailRequests.add(id);
    return acceptsDetail;
  }

  @override
  void dispose() {
    frame.close();
    detail.close();
    acks.close();
  }
}

class ScriptedDetector implements ObjectDetector {
  /// Null simulates a detector that never replies.
  Future<List<Detection>> Function()? next = () async => const [];
  int calls = 0;
  int resets = 0;

  Future<void> Function()? onReset;

  final crops = <Rect?>[];
  @override
  Future<List<Detection>> detect(Uint8List jpeg, {Rect? crop}) {
    calls++;
    crops.add(crop);
    return next?.call() ?? Completer<List<Detection>>().future;
  }

  @override
  Future<void> reset() async {
    resets++;
    await onReset?.call();
  }

  @override
  Future<void> dispose() async {}
}

TofFrame tof(int seq, {int age = 0, bool obstacle = false}) {
  final zones = Uint8List(64);
  for (var col = 0; col < 8; col++) {
    zones[6 * 8 + col] = 110;
    zones[7 * 8 + col] = 87;
  }
  if (obstacle) {
    for (var row = 2; row <= 4; row++) {
      zones[row * 8 + 3] = 20;
      zones[row * 8 + 4] = 20;
    }
  }
  return TofFrame(seq: seq, cols: 8, rows: 8, zones: zones, ageMs: age);
}

class Rig {
  Rig({
    FakeSensorLink? sensor,
    FakeCameraLink? camera,
    this.detector,
    GuidanceProbe? probe,
    CaneSettings settings = const CaneSettings(fallDetection: false),
  }) : sensor = sensor ?? FakeSensorLink(),
       camera = camera ?? FakeCameraLink() {
    speech.clock = () => now;
    engine = GuidanceEngine(
      sensor: this.sensor,
      camera: this.camera,
      settings: settings,
      speech: speech,
      phoneHaptics: phone,
      detector: detector,
      probe: probe,
      geometry: const CaneGeometry(tofHFovDeg: 45, tofVFovDeg: 45),
      clock: () => now,
    );
    addTearDown(engine.dispose);
    addTearDown(this.sensor.dispose);
    addTearDown(this.camera.dispose);
  }

  final FakeSensorLink sensor;
  final FakeCameraLink camera;
  final ScriptedDetector? detector;
  final speech = RecordingSpeech();
  final phone = RecordingPhoneHaptics();
  late final GuidanceEngine engine;
  Duration now = Duration.zero;
  int _tof = 0;
  int _frame = 0;
  int _imu = 0;

  Future<void> run(
    Duration span, {
    TofFrame? Function(int seq)? tofFeed,
    CameraFrame? Function(int seq)? frameFeed,
    ImuSample Function(int seq)? imuFeed,
  }) async {
    final end = now + span;
    while (now < end) {
      now += const Duration(milliseconds: 50);
      final frame = tofFeed?.call(_tof);
      if (frame != null) {
        // Supply fresh orientation so these tests isolate route failures.
        final seq = _imu++ & 255;
        sensor.imu.add(
          imuFeed?.call(seq) ??
              ImuSample(
                seq: seq,
                pitchDeg: -8,
                rollDeg: 0,
                headingDeg: 0,
                accelG: (0, 0, 1),
                gyroDps: 0,
              ),
        );
        _tof++;
        sensor.tof.add(frame);
      }
      final picture = frameFeed?.call(_frame);
      if (picture != null) {
        _frame++;
        camera.frame.add(picture);
      }
      await Future<void>.delayed(Duration.zero);
      engine.step();
      await Future<void>.delayed(Duration.zero);
    }
  }
}
