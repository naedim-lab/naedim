import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/guidance/engine.dart';
import 'package:naedim/core/links/ble_sensor_link.dart';
import 'package:naedim/core/links/links.dart';
import 'package:naedim/core/links/ws_camera_link.dart';
import 'package:naedim/core/model/events.dart';
import 'package:naedim/core/model/hazard.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/core/perception/detection.dart';
import 'package:naedim/core/perception/geometry.dart';
import 'package:naedim/core/protocol/haptic_command.dart';

import 'support/bench.dart';
import 'support/recorders.dart';
import 'support/repo.dart';

// Inject detections to isolate transport, guidance, and motor control.
class ScriptedDetector implements ObjectDetector {
  List<Detection> detections = [];
  int frames = 0;
  @override
  Future<List<Detection>> detect(Uint8List jpeg, {Rect? crop}) async {
    expect(jpeg.take(2), [255, 216]);
    frames++;
    return detections;
  }

  @override
  Future<void> reset() async {}

  @override
  Future<void> dispose() async {}
}

void main() {
  test('telemetry drives motors and guidance handles board failures', () async {
    final nano = await FirmwareBench.start('nano');
    addTearDown(nano.close);
    final cameraBoard = await FirmwareBench.start('camera');
    addTearDown(cameraBoard.close);
    final ble = FirmwareBle(nano);
    addTearDown(ble.close);
    final cameraServer = CameraServer(cameraBoard);
    await cameraServer.start();
    addTearDown(cameraServer.close);
    final sensor = BleSensorLink(ble);
    final camera = WsCameraLink(uri: cameraServer.uri);
    addTearDown(sensor.dispose);
    addTearDown(camera.dispose);
    final detector = ScriptedDetector();
    final phone = RecordingPhoneHaptics();
    final speech = RecordingSpeech();
    var now = Duration.zero;
    var sensorPowered = true;
    var cameraPowered = true;
    final engine = GuidanceEngine(
      sensor: sensor,
      camera: camera,
      settings: const CaneSettings(fallDetection: false),
      // Use the app's physical VL53L5CX optics for target placement.
      geometry: const CaneGeometry(tofHFovDeg: 45, tofVFovDeg: 45),
      speech: speech,
      phoneHaptics: phone,
      detector: detector,
      clock: () => now,
    );
    addTearDown(engine.dispose);
    final trace = BenchTrace('round-trip');
    await sensor.connect();
    await camera.connect();
    await until(
      () =>
          sensor.state.value == LinkState.connected &&
          camera.state.value == LinkState.connected &&
          cameraServer.sockets.isNotEmpty,
      'Both production phone links must connect',
    );
    engine.start();
    final fixture = jsonDecode(
      contract('protocol/wire_fixtures.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final ground = <int>[
      for (final packet in fixture['groundTof'] as List)
        ...(packet as List).cast<int>().skip(4),
    ];

    List<int> grid(int ms) {
      final zones = [...ground];
      final phase = (ms ~/ 2500) % 8;
      if (phase >= 1 && phase <= 4) {
        final col = phase == 1
            ? 0
            : phase == 3
            ? 7
            : 3;
        final range = phase == 4
            ? 15
            : phase == 2
            ? 22
            : 60;
        // Place three agreeing returns in the same lateral zone.
        for (var row = 2; row <= 4; row++) {
          zones[row * 8 + col] = range;
        }
      }
      return zones;
    }

    Future<void> advanceTo(int target) async {
      while (now.inMilliseconds < target) {
        now += const Duration(milliseconds: 50);
        if (sensorPowered) {
          ble.publish(await nano.call('tick ${now.inMilliseconds}'));
          ble.publish(await nano.sample(grid(now.inMilliseconds)));
        }
        if (cameraPowered) {
          cameraServer.frame(
            await cameraBoard.call('tick ${now.inMilliseconds}'),
          );
        }
        await flushEvents();
        engine.step();
        await flushEvents();
        await nano.call('inspect');
        await cameraServer.drain();
        // Deliver the ACK before advancing the simulated clock.
        await flushEvents();
        await cameraBoard.call('inspect');
      }
    }

    void checkpoint(String name) => trace.checkpoint(name, {
      'ms': now.inMilliseconds,
      'mode': engine.mode.name,
      'phone': engine.haptics.encode().toList(),
      'camera_motors': cameraBoard.last['motors'],
      'camera_commands': cameraServer.sent.length,
    });

    await advanceTo(1100);
    expect(engine.mode, GuidanceMode.full);
    expect(engine.primary, isNull);
    expect(detector.frames, greaterThan(0));
    expect(sensor.status.value?.batteryKnown, isFalse);
    checkpoint('both boards, clear ground');

    for (final (ms, zone) in [
      (2700, Zone.left),
      (5200, Zone.center),
      (7700, Zone.right),
    ]) {
      // Place side hazards within camera pad range and outside the ToF cone.
      detector.detections = [
        if (zone == Zone.left)
          const Detection(
            label: 'person',
            score: .95,
            box: Rect.fromLTWH(.02, .01, .3, .98),
          ),
        if (zone == Zone.right)
          const Detection(
            label: 'person',
            score: .95,
            box: Rect.fromLTWH(.68, .01, .3, .98),
          ),
      ];
      await advanceTo(ms);
      expect(
        engine.hazards.any((hazard) => hazard.zone == zone),
        isTrue,
        reason:
            'Actual Nano bytes must create a $zone hazard. '
            'Hazards: ${engine.hazards}. '
            'ToF: ${engine.tofAnalysis.observations}. '
            'Sensor alive: ${engine.sensorAlive}. '
            'Cells: ${engine.tofAnalysis.cells.map((c) => c.name[0]).join()}. '
            'Frame: ${engine.tofFrame?.seq} ${engine.tofFrame?.zones}. '
            'IMU pitch: ${engine.lastImu?.pitchDeg}.',
      );
      expect(engine.haptics.intensity(zone), greaterThan(0));
      expect(
        cameraServer.sent.any((bytes) => command(bytes).intensity(zone) > 0),
        isTrue,
      );
      // Sample a full 680 ms cycle to catch the 180 ms pulse.
      var observed = false;
      for (var i = 0; i < 16; i++) {
        await advanceTo(now.inMilliseconds + 50);
        if ((cameraBoard.last['motors'] as List)[zone.index] > 0) {
          observed = true;
        }
      }
      expect(
        observed,
        isTrue,
        reason: '$zone must reach firmware motor output',
      );
      checkpoint('$zone obstacle round trip');
    }
    detector.detections = const [];
    expect(engine.padRoute, PadRouteState.confirmed);

    await advanceTo(10200);
    expect(engine.primary?.severity, Severity.danger);
    expect(
      cameraServer.sent.any(
        (bytes) => command(bytes).pattern == HapticPattern.alarm,
      ),
      isTrue,
    );
    expect(cameraBoard.last['motors'], [255, 255, 255]);
    checkpoint('near obstacle, all three emergency');

    engine.pause();
    await flushEvents();
    await cameraServer.drain();
    await flushEvents();
    await cameraBoard.call('inspect');
    expect(command(cameraServer.sent.last).isSilent, isTrue);
    expect(cameraBoard.last['motors'], [0, 0, 0]);
    checkpoint('phone OFF stills the pad');

    await advanceTo(20000);
    engine.start();
    cameraPowered = false;
    await camera.disconnect();
    await cameraBoard.call('disconnect');
    await advanceTo(20200);
    expect(engine.mode, GuidanceMode.sensorOnly);
    expect(engine.padReachable, isFalse);
    expect(await engine.testPad({Zone.left}), isFalse);
    expect(phone.played, isNotEmpty);
    await advanceTo(22600);
    expect(speech.texts, contains(engine.copy.noPadSensorOnlyPhone));
    checkpoint('camera power loss, ToF still detects, phone vibrates');

    cameraPowered = true;
    await camera.connect();
    await until(
      () => camera.state.value == LinkState.connected,
      'Camera reconnect',
    );
    await advanceTo(22900);
    expect(engine.mode, GuidanceMode.full);
    sensorPowered = false;
    await sensor.disconnect();
    detector.detections = const [
      Detection(
        label: 'person',
        score: .95,
        box: Rect.fromLTWH(.65, .1, .25, .8),
      ),
    ];
    await advanceTo(23900);
    expect(engine.mode, GuidanceMode.cameraOnly);
    expect(
      engine.hazards.any(
        (h) => h.kind == HazardKind.person && h.zone == Zone.right,
      ),
      isTrue,
    );
    expect(engine.haptics.right, greaterThan(0));
    expect(cameraServer.sent.any((bytes) => command(bytes).right > 0), isTrue);
    final beforeCamera = cameraServer.sent.length;
    expect(await engine.testPad({Zone.right}), isTrue);
    await until(
      () => cameraServer.sent.length > beforeCamera,
      'WS command delivered',
    );
    await cameraServer.drain();
    await cameraBoard.call('inspect');
    expect(cameraBoard.last['motors'], [0, 0, 255]);
    expect(engine.padRoute, PadRouteState.confirmed);
    checkpoint('Nano power loss, camera still detects and actuates');

    engine.triggerEmergency(EmergencyReason.manual);
    await advanceTo(23950);
    expect(command(cameraServer.sent.last).pattern, HapticPattern.sos);
    expect(cameraBoard.last['motors'], [255, 255, 255]);
    checkpoint('camera-only emergency uses all three');

    cameraPowered = false;
    await camera.disconnect();
    await cameraBoard.call('disconnect');
    await advanceTo(24200);
    expect(engine.mode, GuidanceMode.offline);
    expect(phone.played.last.pattern, HapticPattern.sos);
    checkpoint('both boards lost, phone fallback');

    engine.cancelEmergency();
    detector.detections = [];
    sensorPowered = cameraPowered = true;
    await sensor.connect();
    await camera.connect();
    await until(
      () =>
          sensor.state.value == LinkState.connected &&
          camera.state.value == LinkState.connected,
      'Both boards reconnect',
    );
    await advanceTo(24600);
    expect(engine.mode, GuidanceMode.full);
    checkpoint('both boards recovered');
  }, timeout: const Timeout(Duration(seconds: 45)));

  test(
    'firmware rejects replay and malformed writes and expires the lease',
    () async {
      final trace = BenchTrace('leases');
      for (final name in ['camera']) {
        final board = await FirmwareBench.start(name);
        addTearDown(board.close);
        await board.call('connect');
        await board.call('tick 1000');
        final bytes = const HapticCommand(
          right: 210,
          pattern: HapticPattern.steady,
          seq: 254,
        ).encode();
        expect((await board.send(bytes))['accepted'], isTrue);
        expect(board.last['motors'], [0, 0, 210]);
        await board.call('tick 1200');
        expect((await board.send(bytes))['accepted'], isFalse);
        expect((await board.send([...bytes]..[5] = 253))['accepted'], isFalse);
        expect((await board.send([1, 2, 3]))['accepted'], isFalse);
        expect((await board.send([...bytes]..[3] = 7))['accepted'], isFalse);
        expect((await board.send([...bytes]..[5] = 255))['accepted'], isTrue);
        expect((await board.send([...bytes]..[5] = 0))['accepted'], isTrue);
        await board.call('freeze 1700');
        expect(board.last['phone_fresh'], isTrue);
        await board.call('freeze 1850');
        expect(board.last['phone_fresh'], isFalse);
        expect(board.last['motors'], [0, 0, 0]);
        trace.checkpoint('$name frozen main loop, expired lease', board.last);
        await board.call('disconnect');
        await board.call('connect');
        expect((await board.send([...bytes]..[5] = 0))['accepted'], isTrue);
        trace.checkpoint('$name reconnect starts new sequence', board.last);
      }
    },
  );
}
