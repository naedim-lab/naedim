import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/guidance/engine.dart';
import 'package:naedim/core/links/links.dart';
import 'package:naedim/core/model/events.dart';
import 'package:naedim/core/model/hazard.dart';
import 'package:naedim/core/perception/detection.dart';
import 'package:naedim/core/protocol/haptic_command.dart';
import 'package:naedim/core/protocol/imu_sample.dart';
import 'package:naedim/core/protocol/tof_frame.dart';
import 'package:naedim/core/protocol/unit_status.dart';
import 'package:naedim/core/sim/sim_world.dart';

import '../support/fakes.dart';
import '../support/harness.dart';

const _ms = Duration(milliseconds: 1);
final _jpeg = Uint8List.fromList([0xff, 0xd8, 0xff, 0xd9]);

/// The radio accepts writes while the command handler sends no acknowledgement.
class DeafCamera extends FakeCameraLink {
  final written = <HapticCommand>[];
  bool deaf = true;
  bool refuse = false;
  @override
  Future<bool> sendHaptics(HapticCommand command) async {
    written.add(command);
    if (refuse) {
      acks.add(HapticAck(seq: command.seq, accepted: false));
    } else if (!deaf) {
      acks.add(HapticAck(seq: command.seq, accepted: true));
    }
    return true;
  }
}

UnitStatus status({bool supervised = false, bool ok = false}) => UnitStatus(
  batteryPercent: 80,
  charging: false,
  sensorOk: true,
  imuOk: true,
  hapticOk: ok,
  hapticSupervised: supervised,
  firmware: (0, 2, 0),
  rateHz: 15,
  uptime: Duration.zero,
);

const _person = Detection(
  label: 'person',
  score: .95,
  box: Rect.fromLTWH(.3, .01, .4, .98),
);

void main() {
  test('a ToF stop after a camera warning reaches the pad at once', () async {
    // Once ToF measures the camera hazard, the same obstacle must still drive the pad.
    final rig = Rig()..engine.start();
    const near = Detection(
      label: 'person',
      score: .95,
      box: Rect.fromLTWH(.25, .01, .5, .98),
    );
    CameraFrame picture(int seq) =>
        CameraFrame(seq: seq, annotations: const [near]);
    await rig.run(_ms * 1500, tofFeed: tof, frameFeed: picture);
    expect(rig.engine.primary?.severity, Severity.warning);
    expect(rig.engine.haptics.isSilent, isFalse);

    TofFrame measured(int seq) {
      final zones = Uint8List.fromList(tof(seq).zones);
      for (var row = 2; row <= 4; row++) {
        zones[row * 8 + 3] = 40;
        zones[row * 8 + 4] = 40;
      }
      return TofFrame(seq: seq, cols: 8, rows: 8, zones: zones);
    }

    await rig.run(_ms * 150, tofFeed: measured, frameFeed: picture);
    expect(rig.engine.primary?.severity, Severity.danger);
    expect(rig.engine.primary?.distanceIsEstimate, isFalse);
    expect(rig.engine.haptics.isSilent, isFalse);
  });

  group('a pad command that was sent but not applied', () {
    test(
      'pad ACK timeout triggers phone fallback with the sensor connected',
      () async {
        final pad = DeafCamera();
        final rig = Rig(camera: pad)..engine.start();
        await rig.run(_ms * 1000, tofFeed: (seq) => tof(seq, obstacle: true));
        expect(rig.engine.primary, isNotNull);
        expect(pad.written, isNotEmpty);
        expect(rig.engine.sensorAlive, isTrue);
        expect(rig.sensor.state.value, LinkState.connected);
        expect(rig.engine.padRoute, PadRouteState.failed);
        expect(rig.engine.padReachable, isFalse);
        expect(
          rig.engine.events.map((e) => e.title),
          contains('Camera unit pad is not responding'),
        );

        final firstUnanswered = pad.written.first.seq;
        final firstMoved = rig.phone.played.first.seq;
        expect(firstMoved - firstUnanswered, lessThanOrEqualTo(3));
      },
    );

    test('falls back to the phone when no board answers', () async {
      final pad = DeafCamera();
      final rig = Rig(camera: pad)..engine.start();
      await rig.run(_ms * 1000, tofFeed: (seq) => tof(seq, obstacle: true));
      expect(rig.engine.padReachable, isFalse);
      expect(rig.phone.played, isNotEmpty);

      await rig.run(_ms * 2500, tofFeed: (seq) => tof(seq, obstacle: true));
      expect(
        rig.speech.texts.where((t) => t.contains('pad is not responding')),
        ['The cane pad is not responding. The phone will vibrate instead.'],
      );
    });

    test('an answer to a command never sent changes nothing', () async {
      final pad = DeafCamera();
      final rig = Rig(camera: pad)..engine.start();
      await rig.run(_ms * 1000, tofFeed: (seq) => tof(seq, obstacle: true));
      expect(rig.engine.padRoute, PadRouteState.failed);
      final sent = {for (final c in pad.written) c.seq};
      final stray = List.generate(
        256,
        (i) => i,
      ).firstWhere((seq) => !sent.contains(seq));
      pad.acks.add(HapticAck(seq: stray, accepted: true));
      await Future<void>.delayed(Duration.zero);
      expect(rig.engine.padRoute, PadRouteState.failed);
    });

    test('an answer after its deadline changes nothing', () async {
      final pad = DeafCamera();
      final rig = Rig(camera: pad)..engine.start();
      await rig.run(_ms * 1000, tofFeed: (seq) => tof(seq, obstacle: true));
      expect(rig.engine.padRoute, PadRouteState.failed);
      final last = pad.written.last.seq;
      rig.now += _ms * 300;
      pad.acks.add(HapticAck(seq: last, accepted: true));
      await Future<void>.delayed(Duration.zero);
      expect(rig.engine.padRoute, PadRouteState.failed);
    });

    test('an answer from an earlier connection changes nothing', () async {
      final pad = DeafCamera();
      final rig = Rig(camera: pad)..engine.start();
      await rig.run(_ms * 1000, tofFeed: (seq) => tof(seq, obstacle: true));
      final last = pad.written.last.seq;
      pad.state.value = LinkState.disconnected;
      pad.state.value = LinkState.connected;
      pad.acks.add(HapticAck(seq: last, accepted: true));
      await Future<void>.delayed(Duration.zero);
      expect(rig.engine.padRoute, PadRouteState.untested);
    });

    test('a refused command counts as not delivered', () async {
      final pad = DeafCamera()
        ..deaf = false
        ..refuse = true;
      final rig = Rig(camera: pad)..engine.start();
      await rig.run(_ms * 500, tofFeed: (seq) => tof(seq, obstacle: true));
      expect(rig.engine.padRoute, PadRouteState.failed);
      expect(rig.phone.played.where((c) => !c.isSilent), isNotEmpty);
    });

    test('the board is used again as soon as it answers', () async {
      final pad = DeafCamera();
      final rig = Rig(camera: pad)..engine.start();
      await rig.run(_ms * 3000, tofFeed: (seq) => tof(seq, obstacle: true));
      expect(rig.engine.padRoute, PadRouteState.failed);

      pad.deaf = false;
      await rig.run(_ms * 500, tofFeed: (seq) => tof(seq, obstacle: true));
      expect(rig.engine.padRoute, PadRouteState.confirmed);
      final moved = rig.phone.played.length;
      await rig.run(_ms * 1000, tofFeed: (seq) => tof(seq, obstacle: true));
      expect(rig.phone.played.length, moved);
      expect(rig.speech.texts, contains('Camera unit pad is back.'));
    });

    test('pad test requires a board acknowledgement', () async {
      final pad = DeafCamera();
      final rig = Rig(camera: pad);
      expect(await rig.engine.testPad({Zone.right}), isFalse);
      expect(pad.written, hasLength(1));
      expect(rig.phone.played, hasLength(1));

      pad.deaf = false;
      expect(await rig.engine.testPad({Zone.right}), isTrue);
      expect(rig.engine.padRoute, PadRouteState.confirmed);
    });
  });

  group('a board with a broken sensor but a working pad', () {
    test(
      'a camera unit with a dead camera still carries ToF warnings',
      () async {
        final pad = DeafCamera()..deaf = false;
        final rig = Rig(camera: pad)..engine.start();
        await rig.run(_ms * 2000, tofFeed: (seq) => tof(seq, obstacle: true));
        expect(rig.engine.cameraAlive, isFalse);
        expect(rig.engine.mode, GuidanceMode.sensorOnly);
        expect(rig.engine.primary, isNotNull);
        expect(rig.engine.padRoute, PadRouteState.confirmed);
        expect(pad.written.where((c) => !c.isSilent), isNotEmpty);
      },
    );

    test(
      'a board reporting a driver fault is not used while it lasts',
      () async {
        final pad = DeafCamera()..deaf = false;
        pad.status.value = status(supervised: true, ok: false);
        final rig = Rig(camera: pad);
        expect(rig.engine.padRoute, PadRouteState.faulted);
        expect(await rig.engine.testPad({Zone.left}), isFalse);
        expect(pad.written, isEmpty);
        expect(rig.phone.played, hasLength(1));

        pad.status.value = status();
        expect(await rig.engine.testPad({Zone.left}), isTrue);
        expect(pad.written, hasLength(1));
      },
    );

    test(
      'a faulted driver accepting commands does not silence the phone',
      () async {
        final pad = DeafCamera()..deaf = false;
        pad.status.value = status(supervised: true, ok: false);
        final rig = Rig(camera: pad)..engine.start();
        await rig.run(_ms * 600, tofFeed: (seq) => tof(seq, obstacle: true));
        expect(rig.engine.primary, isNotNull);
        expect(pad.written, isEmpty);
        expect(rig.engine.padReachable, isFalse);
        expect(rig.phone.played, isNotEmpty);
        await rig.run(_ms * 600, tofFeed: (seq) => tof(seq, obstacle: true));
        expect(
          rig.speech.texts,
          contains(
            'The cane pad has a motor fault. The phone will vibrate instead.',
          ),
        );

        pad.status.value = status(supervised: true, ok: true);
        await rig.run(_ms * 300, tofFeed: (seq) => tof(seq, obstacle: true));
        expect(pad.written.where((c) => !c.isSilent), isNotEmpty);
        expect(rig.engine.padRoute, PadRouteState.confirmed);
      },
    );
  });

  group('object recognition that fails', () {
    Future<Rig> walking(
      ScriptedDetector detector, {
      bool sensor = false,
    }) async {
      final link = FakeSensorLink();
      if (!sensor) link.state.value = LinkState.disconnected;
      final rig = Rig(sensor: link, detector: detector)..engine.start();
      return rig;
    }

    CameraFrame picture(int seq) => CameraFrame(seq: seq, jpeg: _jpeg);

    test('is not reported as an empty scene or a clear path', () async {
      final detector = ScriptedDetector()
        ..next = () async => throw StateError('model failed to load');
      final rig = await walking(detector);
      await rig.run(_ms * 1500, frameFeed: picture);
      expect(detector.calls, greaterThanOrEqualTo(3));
      expect(rig.engine.cameraAlive, isTrue);
      expect(rig.engine.visionOk, isFalse);
      expect(rig.engine.mode, GuidanceMode.offline);
      expect(
        rig.speech.texts,
        contains('Object recognition stopped. No warnings from the phone.'),
      );
      final summary = rig.engine.describeScene();
      expect(summary, contains('Object recognition is not working'));
      expect(summary, isNot(contains('clear')));
      expect(summary, isNot(contains('Nothing')));
    });

    test('one bad picture does not take recognition away', () async {
      final detector = ScriptedDetector();
      final rig = await walking(detector);
      await rig.run(_ms * 500, frameFeed: picture);
      expect(rig.engine.mode, GuidanceMode.cameraOnly);
      detector.next = () async => throw const FormatException('bad picture');
      await rig.run(_ms * 100, frameFeed: picture);
      detector.next = () async => const [];
      await rig.run(_ms * 500, frameFeed: picture);
      expect(rig.engine.visionOk, isTrue);
      expect(rig.engine.mode, GuidanceMode.cameraOnly);
    });

    test('distance guidance continues and reports inference failure', () async {
      final detector = ScriptedDetector();
      final rig = await walking(detector, sensor: true);
      await rig.run(_ms * 1000, tofFeed: tof, frameFeed: picture);
      expect(rig.engine.mode, GuidanceMode.full);
      detector.next = () async => throw StateError('inference failed');
      await rig.run(_ms * 1500, tofFeed: tof, frameFeed: picture);
      expect(rig.engine.mode, GuidanceMode.sensorOnly);
      expect(
        rig.speech.texts,
        contains('Object recognition stopped. Distance sensing still works.'),
      );
      expect(
        rig.engine.describeScene(),
        endsWith('Object recognition is not working.'),
      );

      detector.next = () async => const [];
      await rig.run(_ms * 500, tofFeed: tof, frameFeed: picture);
      expect(rig.engine.mode, GuidanceMode.full);
      expect(rig.speech.texts.last, 'Object recognition is back.');
    });

    test('a detector that never answers is given up on and replaced', () async {
      final detector = ScriptedDetector()..next = null;
      final rig = await walking(detector);
      await rig.run(_ms * 2900, frameFeed: picture);
      expect(detector.calls, 1);
      expect(rig.engine.vision, VisionState.starting);
      expect(rig.engine.visionOk, isFalse);
      await rig.run(_ms * 300, frameFeed: picture);
      expect(rig.engine.vision, VisionState.failed);
      expect(rig.engine.mode, GuidanceMode.offline);
      expect(
        rig.speech.texts,
        contains('Object recognition stopped. No warnings from the phone.'),
      );
      expect(detector.resets, 1);
      expect(detector.calls, 2);

      detector.next = () async => const [_person];
      await rig.run(_ms * 3500, frameFeed: picture);
      expect(rig.engine.visionOk, isTrue);
      expect(rig.engine.mode, GuidanceMode.cameraOnly);
    });

    test('recognition stays failed until a new worker answers', () async {
      // Simulate a TFLite worker that refuses requests while busy.
      final detector = ScriptedDetector();
      detector.next = () => detector.calls == 1
          ? Completer<List<Detection>>().future
          : Future.error(StateError('Detector is still busy'));
      final rig = await walking(detector);
      await rig.run(_ms * 3500, frameFeed: picture);
      expect(detector.resets, greaterThanOrEqualTo(1));
      expect(rig.engine.vision, VisionState.failed);
      await rig.run(_ms * 1000, frameFeed: picture);
      expect(rig.engine.vision, VisionState.failed);
      expect(rig.engine.mode, GuidanceMode.offline);
    });

    test('a worker that cannot be replaced yet is tried again later', () async {
      final detector = ScriptedDetector()..next = null;
      detector.onReset = () async => throw StateError('still stuck');
      final rig = await walking(detector);
      await rig.run(_ms * 3200, frameFeed: picture);
      expect(detector.resets, 1);
      await rig.run(_ms * 1000, frameFeed: picture);
      expect(rig.engine.vision, VisionState.failed);
      detector
        ..onReset = null
        ..next = () async => const [];
      await rig.run(_ms * 3000, frameFeed: picture);
      expect(detector.resets, 2);
      expect(rig.engine.visionOk, isTrue);
    });

    test('a result counted as recognition is also used', () async {
      final detector = ScriptedDetector();
      final rig = await walking(detector);
      // The result arrives within budget. The next engine step falls outside it.
      detector.next = () async {
        rig.now += _ms * 690;
        return const [_person];
      };
      await rig.run(_ms * 2000, frameFeed: picture);
      expect(rig.engine.visionOk, isTrue);
      expect(rig.engine.hazards, isNotEmpty);
    });

    test('pausing is not a recognition fault', () async {
      final detector = ScriptedDetector();
      final link = FakeSensorLink()..state.value = LinkState.disconnected;
      final rig = Rig(sensor: link, detector: detector);
      await rig.run(_ms * 5000, frameFeed: picture);
      expect(detector.calls, 0);
      expect(rig.engine.vision, VisionState.starting);
      expect(
        rig.engine.events.map((e) => e.title),
        isNot(contains('Object recognition stopped')),
      );

      rig.engine.start();
      expect(
        rig.speech.texts.last,
        'Guidance on. Object recognition is starting. The sensor unit is not '
        'connected.',
      );
      await rig.run(_ms * 300, frameFeed: picture);
      expect(rig.engine.mode, GuidanceMode.cameraOnly);
      expect(
        rig.speech.texts,
        contains('Object recognition is ready. Sensor unit is still offline.'),
      );
      expect(rig.engine.padReachable, isTrue);
    });

    test(
      'a camera that drops during a stuck inference gets a new worker',
      () async {
        final detector = ScriptedDetector()..next = null;
        final rig = await walking(detector);
        await rig.run(_ms * 500, frameFeed: picture);
        expect(detector.calls, 1);
        rig.camera.state.value = LinkState.disconnected;
        rig.camera.state.value = LinkState.connected;
        await Future<void>.delayed(Duration.zero);
        expect(detector.resets, 1);
        detector.next = () async => const [];
        await rig.run(_ms * 500, frameFeed: picture);
        expect(rig.engine.visionOk, isTrue);
      },
    );

    test('inference too slow to act on is not working recognition', () async {
      final detector = ScriptedDetector();
      final rig = await walking(detector);
      // Every reply exceeds the 700 ms freshness budget.
      detector.next = () async {
        rig.now += _ms * 800;
        return const [_person];
      };
      await rig.run(_ms * 5000, frameFeed: picture);
      expect(detector.calls, greaterThan(3));
      expect(rig.engine.vision, VisionState.slow);
      expect(rig.engine.visionOk, isFalse);
      expect(rig.engine.mode, GuidanceMode.offline);
      expect(rig.engine.hazards, isEmpty);
      expect(
        rig.speech.texts,
        contains('Object recognition stopped. No warnings from the phone.'),
      );

      detector.next = () async => const [_person];
      await rig.run(_ms * 500, frameFeed: picture);
      expect(rig.engine.visionOk, isTrue);
    });

    test(
      'an answer that arrives after the camera reconnected is dropped',
      () async {
        final late_ = Completer<List<Detection>>();
        final detector = ScriptedDetector()..next = () => late_.future;
        final rig = await walking(detector);
        await rig.run(_ms * 100, frameFeed: picture);
        rig.camera.state.value = LinkState.disconnected;
        rig.camera.state.value = LinkState.connected;
        detector.next = () async => const [];
        late_.complete(const [_person]);
        await rig.run(_ms * 600, frameFeed: picture);
        expect(rig.engine.detections, isEmpty);
        expect(rig.engine.hazards, isEmpty);
      },
    );

    test('pictures with no detector at all are not perception', () async {
      final sensor = FakeSensorLink()..state.value = LinkState.disconnected;
      final rig = Rig(sensor: sensor)..engine.start();
      await rig.run(_ms * 500, frameFeed: picture);
      expect(rig.engine.cameraAlive, isTrue);
      expect(rig.engine.mode, GuidanceMode.offline);
    });
  });

  test(
    'a camera that recognises nothing does not call the path clear',
    () async {
      final sensor = FakeSensorLink()..state.value = LinkState.disconnected;
      final rig = Rig(sensor: sensor)..engine.start();
      await rig.run(
        _ms * 500,
        frameFeed: (seq) => CameraFrame(seq: seq, annotations: const []),
      );
      expect(rig.engine.mode, GuidanceMode.cameraOnly);
      final summary = rig.engine.describeScene();
      expect(summary, contains('cannot tell whether the path is clear'));
      expect(summary, isNot(contains('looks clear')));
    },
  );

  group('freshness', () {
    test('a repeated picture does not keep the camera alive', () async {
      final sensor = FakeSensorLink()..state.value = LinkState.disconnected;
      final rig = Rig(sensor: sensor);
      CameraFrame same(int _) => const CameraFrame(seq: 7, annotations: []);
      await rig.run(_ms * 500, frameFeed: same);
      expect(rig.engine.cameraAlive, isTrue);
      await rig.run(_ms * 3000, frameFeed: same);
      expect(rig.engine.cameraAlive, isFalse);
      expect(rig.engine.mode, GuidanceMode.offline);
    });

    test('a picture that arrives out of order is ignored', () async {
      final rig = Rig();
      rig.camera.frame.add(const CameraFrame(seq: 10, annotations: []));
      rig.now = _ms * 2000;
      rig.camera.frame.add(const CameraFrame(seq: 9, annotations: []));
      rig.engine.step();
      rig.now = _ms * 2600;
      rig.engine.step();
      expect(rig.engine.cameraAlive, isFalse);
    });

    test('the picture counter wraps without a gap', () async {
      final rig = Rig();
      for (final seq in [65534, 65535, 0, 1]) {
        rig.now += _ms * 200;
        rig.camera.frame.add(CameraFrame(seq: seq, annotations: const []));
      }
      rig.now += _ms * 2400;
      expect(rig.engine.cameraAlive, isTrue);
    });

    test('a reconnected board may restart its counters', () async {
      final rig = Rig();
      rig.sensor.tof.add(tof(200));
      rig.camera.frame.add(const CameraFrame(seq: 5000, annotations: []));
      for (final link in <UnitLink>[rig.sensor, rig.camera]) {
        (link.state as dynamic).value = LinkState.disconnected;
        (link.state as dynamic).value = LinkState.connected;
      }
      rig.now = _ms * 5000;
      rig.sensor.tof.add(tof(0));
      rig.camera.frame.add(const CameraFrame(seq: 0, annotations: []));
      expect(rig.engine.sensorAlive, isTrue);
      expect(rig.engine.cameraAlive, isTrue);
    });

    test('a quick reconnect does not count old data as new', () async {
      final rig = Rig()..engine.start();
      await rig.run(
        _ms * 500,
        tofFeed: (seq) => tof(seq, obstacle: true),
        frameFeed: (seq) => CameraFrame(seq: seq, annotations: const [_person]),
      );
      expect(rig.engine.mode, GuidanceMode.full);
      expect(rig.engine.hazards, isNotEmpty);
      for (final link in <UnitLink>[rig.sensor, rig.camera]) {
        (link.state as dynamic).value = LinkState.disconnected;
      }
      rig.now += _ms * 100;
      for (final link in <UnitLink>[rig.sensor, rig.camera]) {
        (link.state as dynamic).value = LinkState.connected;
      }
      rig.engine.step();
      expect(rig.engine.sensorAlive, isFalse);
      expect(rig.engine.cameraAlive, isFalse);
      expect(rig.engine.mode, GuidanceMode.offline);
      expect(rig.engine.hazards, isEmpty);
      expect(rig.engine.tofFrame, isNull);
      expect(rig.engine.lastImu, isNull);
    });

    test('ToF recovers promptly after a gap longer than its counter', () {
      final rig = Rig();
      rig.sensor.tof.add(tof(0));
      rig.now = _ms * 9000;
      rig.sensor.tof.add(tof(135));
      expect(rig.engine.sensorAlive, isFalse);
      rig.sensor.tof.add(tof(136));
      expect(rig.engine.tofFrame!.seq, 136);
      expect(rig.engine.sensorAlive, isTrue);
    });

    test('two packets far apart in time do not resynchronise', () {
      final rig = Rig();
      rig.sensor.tof.add(tof(10));
      rig.now = _ms * 5000;
      rig.sensor.tof.add(tof(200));
      rig.now = _ms * 9000;
      rig.sensor.tof.add(tof(201));
      expect(rig.engine.sensorAlive, isFalse);
      rig.now += _ms * 66;
      rig.sensor.tof.add(tof(202));
      expect(rig.engine.sensorAlive, isTrue);
    });

    test('a ToF that sees no ground does not call the path clear', () async {
      final rig = Rig()..engine.start();
      await rig.run(
        _ms * 1000,
        tofFeed: (seq) =>
            TofFrame(seq: seq, cols: 8, rows: 8, zones: Uint8List(64)),
      );
      expect(rig.engine.sensorAlive, isTrue);
      final summary = rig.engine.describeScene();
      expect(summary, isNot(contains('clear')));
      expect(summary, contains('Nothing detected close ahead'));
    });

    test('one stray packet after a gap does not revive the sensor', () {
      final rig = Rig();
      rig.sensor.tof.add(tof(10));
      rig.now = _ms * 5000;
      rig.sensor.tof.add(tof(10));
      rig.sensor.tof.add(tof(200));
      expect(rig.engine.sensorAlive, isFalse);
      expect(rig.engine.tofFrame!.seq, 10);
    });

    test('a repeated orientation reading is not a new one', () {
      final rig = Rig();
      ImuSample imu(int seq, double pitch) => ImuSample(
        seq: seq,
        pitchDeg: pitch,
        rollDeg: 0,
        headingDeg: 0,
        accelG: (0, 0, 1),
        gyroDps: 0,
      );
      rig.sensor.imu.add(imu(5, -8));
      rig.sensor.imu.add(imu(5, 30));
      rig.sensor.imu.add(imu(4, 30));
      expect(rig.engine.lastImu!.pitchDeg, -8);
      rig.sensor.imu.add(imu(6, -9));
      expect(rig.engine.lastImu!.pitchDeg, -9);
    });

    test('ToF is read with the cane angle from when it was measured', () async {
      ImuSample held(int seq, double pitch) => ImuSample(
        seq: seq,
        pitchDeg: pitch,
        rollDeg: 0,
        headingDeg: 0,
        accelG: (0, 0, 1),
        gyroDps: 0,
      );
      // These returns indicate floor at capture time. The cane points up by delivery.
      Future<bool> groundSeen({required bool matched}) async {
        final rig = Rig()..engine.start();
        for (var i = 0; i < 6; i++) {
          rig.now += _ms * 40;
          rig.sensor.imu.add(held(i, -8));
        }
        rig.now += _ms * 40;
        rig.sensor.imu.add(held(6, 60));
        rig.now += _ms * 40;
        rig.sensor.imu.add(held(7, 60));
        rig.sensor.tof.add(tof(1, age: matched ? 80 : 0));
        rig.engine.step();
        return rig.engine.tofAnalysis.groundSeen;
      }

      expect(await groundSeen(matched: true), isTrue);
      expect(await groundSeen(matched: false), isFalse);
    });

    test('a late ToF frame cannot replace a newer one', () async {
      final rig = Rig();
      rig.sensor.tof.add(tof(20));
      rig.sensor.tof.add(tof(19, obstacle: true));
      expect(rig.engine.tofFrame!.seq, 20);
    });

    test(
      'depth counts as old from when it was measured, not received',
      () async {
        Future<bool> fused(int age) async {
          final rig = Rig()..engine.start();
          await rig.run(
            _ms * 100,
            tofFeed: (seq) => tof(seq, age: age, obstacle: true),
          );
          rig.now += _ms * 200;
          rig.camera.frame.add(
            const CameraFrame(seq: 1, annotations: [_person]),
          );
          rig.engine.step();
          return rig.engine.hazards.any((h) => h.source == HazardSource.fused);
        }

        // 30 + 200 ms fits the 300 ms fusion window. 200 + 200 ms exceeds it.
        expect(await fused(30), isTrue);
        expect(await fused(200), isFalse);
      },
    );

    test('a measurement too old to date is not used at all', () async {
      final rig = Rig();
      rig.sensor.tof.add(tof(1, age: 255));
      expect(rig.engine.tofFrame, isNull);
      expect(rig.engine.sensorAlive, isFalse);
    });

    test('a picture already stale when it arrives is not acted on', () async {
      final sensor = FakeSensorLink()..state.value = LinkState.disconnected;
      Future<bool> seen(int age) async {
        final rig = Rig(sensor: sensor)..engine.start();
        await rig.run(
          _ms * 400,
          frameFeed: (seq) =>
              CameraFrame(seq: seq, annotations: const [_person], ageMs: age),
        );
        return rig.engine.hazards.isNotEmpty;
      }

      expect(await seen(150), isTrue);
      expect(await seen(700), isFalse);
    });
  });

  group('with the simulated cane', () {
    SimScenario wall() =>
        scene([SimObject(name: 'wall', x: 0, y: 0.6, radius: 0.3, zMax: 2)]);

    test('a camera unit that stops answering hands the pad to the phone', () {
      final h = Harness(scenario: wall());
      h.sim.padDead = true;
      h.runUntil(() => h.engine.primary != null);
      h.run(_ms * 1000);
      expect(h.engine.mode, GuidanceMode.full);
      expect(h.sim.pad, isNull);
      expect(h.engine.padReachable, isFalse);
      expect(h.phone.played.where((c) => !c.isSilent), isNotEmpty);
    });
  });
}
