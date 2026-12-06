import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/guidance/engine.dart';
import 'package:naedim/core/links/links.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/core/model/events.dart';
import 'package:naedim/core/perception/detection.dart';
import 'package:naedim/core/perception/motion.dart';

import '../support/fakes.dart';

const _settings = CaneSettings(demoMode: false, fallDetection: false);
const _person = Detection(
  label: 'person',
  score: .95,
  box: Rect.fromLTWH(.3, .01, .4, .98),
);

CameraFrame _picture(int seq) =>
    CameraFrame(seq: seq, annotations: const [_person]);

Rig _cameraOnly({CaneSettings settings = _settings}) => Rig(
  sensor: FakeSensorLink()..state.value = LinkState.disconnected,
  settings: settings,
)..engine.start();

Rig _sensorOnly({CaneSettings settings = _settings}) => Rig(
  camera: FakeCameraLink()..state.value = LinkState.disconnected,
  settings: settings,
)..engine.start();

void main() {
  test('camera alone still carries warnings on its pad', () async {
    final rig = _cameraOnly();
    await rig.run(const Duration(seconds: 1), frameFeed: _picture);
    expect(rig.engine.mode, GuidanceMode.cameraOnly);
    expect(rig.engine.primary, isNotNull);
    expect(rig.engine.padRoute, PadRouteState.confirmed);
    expect(rig.engine.padReachable, isTrue);
    expect(rig.phone.played.where((c) => !c.isSilent), isEmpty);
    expect(
      rig.engine.describeScene(),
      contains('Sensor unit is not connected.'),
    );
    expect(rig.engine.describeScene(), isNot(contains('clear')));
  });

  test('sensor unit alone says out loud that the cane pad is off', () async {
    final rig = _sensorOnly(
      settings: _settings.copyWith(phoneVibration: false),
    );
    await rig.run(const Duration(seconds: 1));
    expect(rig.speech.texts, isNot(contains(rig.engine.copy.noPadSensorOnly)));
    await rig.run(const Duration(seconds: 2));
    expect(
      rig.speech.texts.where((t) => t == rig.engine.copy.noPadSensorOnly),
      hasLength(1),
    );
    expect(rig.engine.padRoute, PadRouteState.unreachable);
    await rig.run(const Duration(seconds: 5));
    expect(
      rig.speech.texts.where((t) => t == rig.engine.copy.noPadSensorOnly),
      hasLength(1),
    );
  });

  test('sensor-only notice mentions phone vibration when it is on', () async {
    final rig = _sensorOnly();
    await rig.run(const Duration(seconds: 3));
    expect(rig.speech.texts, contains(rig.engine.copy.noPadSensorOnlyPhone));
  });

  test('sensor-only notice repeats after a second camera drop', () async {
    final rig = _sensorOnly();
    await rig.run(const Duration(seconds: 3));
    rig.camera.state.value = LinkState.connected;
    await rig.run(const Duration(seconds: 1));
    rig.camera.state.value = LinkState.disconnected;
    await rig.run(const Duration(seconds: 3));
    expect(
      rig.speech.texts.where((t) => t == rig.engine.copy.noPadSensorOnlyPhone),
      hasLength(2),
    );
  });

  test('no pad notice while the camera unit is connected', () async {
    final rig = Rig(settings: _settings)..engine.start();
    await rig.run(const Duration(seconds: 3), frameFeed: _picture);
    expect(rig.speech.texts, isNot(contains(rig.engine.copy.noPadSensorOnly)));
    expect(
      rig.speech.texts,
      isNot(contains(rig.engine.copy.noPadSensorOnlyPhone)),
    );
  });

  test('manual detail works without Nano and keeps motion unknown', () async {
    final rig = _cameraOnly();
    await rig.run(const Duration(milliseconds: 500), frameFeed: _picture);
    expect(rig.engine.requestLookAhead(), isTrue);
    expect(rig.camera.detailRequests, hasLength(1));
    expect(rig.engine.motion.state, MotionState.unknown);
    expect(rig.engine.requestLookAhead(), isFalse);
    rig.camera.detail.add(
      DetailFrame(id: rig.camera.detailRequests.single, annotations: const []),
    );
    await rig.run(const Duration(milliseconds: 100), frameFeed: _picture);
    expect(rig.engine.lookingAhead, isFalse);
    expect(
      rig.engine.lastLookAhead,
      contains('Nearby ground is not being checked.'),
    );
    expect(rig.engine.requestLookAhead(), isFalse);
    await rig.run(const Duration(seconds: 8), frameFeed: _picture);
    expect(rig.engine.requestLookAhead(), isTrue);
  });

  test('manual look-ahead respects settings, pause, and SOS', () async {
    for (final settings in [
      _settings.copyWith(speechEnabled: false),
      _settings.copyWith(lookAhead: false),
      _settings.copyWith(verbosity: Verbosity.minimal),
    ]) {
      final rig = _cameraOnly(settings: settings);
      expect(rig.engine.requestLookAhead(), isFalse);
      expect(rig.camera.detailRequests, isEmpty);
    }
    final rig = _cameraOnly();
    rig.engine.pause();
    expect(rig.engine.requestLookAhead(), isFalse);
    rig.engine.start();
    rig.engine.triggerEmergency(EmergencyReason.manual);
    expect(rig.engine.requestLookAhead(), isFalse);
    expect(rig.camera.detailRequests, isEmpty);
  });
  for (final failure in ['rejected', 'refused', 'timeout', 'detector']) {
    test(
      'failed detail $failure never claims an empty distant scene',
      () async {
        final camera = FakeCameraLink()..acceptsDetail = failure != 'rejected';
        final detector = ScriptedDetector()
          ..next = () async => throw StateError('detail inference failed');
        final rig = Rig(
          sensor: FakeSensorLink()..state.value = LinkState.disconnected,
          camera: camera,
          detector: detector,
          settings: _settings,
        )..engine.start();
        CameraFrame empty(int seq) =>
            CameraFrame(seq: seq, annotations: const []);
        await rig.run(const Duration(milliseconds: 500), frameFeed: empty);
        expect(rig.engine.visionOk, isTrue);
        expect(rig.engine.requestLookAhead(), isTrue);
        if (failure == 'refused') {
          camera.detail.add(DetailFrame(id: camera.detailRequests.single));
        } else if (failure == 'detector') {
          camera.detail.add(
            DetailFrame(
              id: camera.detailRequests.single,
              jpeg: Uint8List.fromList([1, 2, 3]),
            ),
          );
        }
        await rig.run(const Duration(seconds: 3), frameFeed: empty);
        expect(rig.engine.visionOk, isTrue);
        expect(
          rig.engine.lastLookAhead,
          contains('Nothing further ahead was checked.'),
        );
        expect(
          rig.engine.lastLookAhead,
          isNot(contains('Nothing recognized further ahead.')),
        );
        expect(
          rig.engine.lastLookAhead,
          contains('Nearby ground is not being checked.'),
        );
      },
    );
  }

  test('live ToF cannot stand in for missing camera orientation', () async {
    final rig = Rig(settings: _settings)..engine.start();
    rig.sensor.tof.add(tof(0));
    await rig.run(const Duration(milliseconds: 100), frameFeed: _picture);
    expect(rig.engine.sensorAlive, isTrue);
    expect(rig.engine.cameraOrientationKnown, isFalse);
    expect(rig.engine.requestLookAhead(), isTrue);
    expect(rig.speech.texts, contains(contains('relative to the camera')));
  });
}
