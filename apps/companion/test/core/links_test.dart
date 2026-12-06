import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/links/ble_sensor_link.dart';
import 'package:naedim/core/links/links.dart';
import 'package:naedim/core/links/ws_camera_link.dart';
import 'package:naedim/core/perception/detection.dart';
import 'package:naedim/core/protocol/haptic_command.dart';
import 'package:naedim/core/protocol/imu_sample.dart';
import 'package:naedim/core/protocol/tof_frame.dart';
import 'package:naedim/core/protocol/unit_status.dart';

const _status = UnitStatus(
  batteryPercent: 77,
  charging: false,
  sensorOk: true,
  imuOk: true,
  hapticOk: true,
  firmware: (0, 3, 1),
  rateHz: 15,
  uptime: Duration(seconds: 5),
);

class FakeBle implements BleTransport {
  String? notReady;
  bool present = true;
  int finds = 0;
  int connects = 0;

  String nearby = 'dev-1';
  final wanted = <String?>[];
  final _connection = StreamController<bool>.broadcast();
  final chars = <String, StreamController<Uint8List>>{};

  void notify(String characteristic, Uint8List value) =>
      chars[characteristic]!.add(value);
  void drop() => _connection.add(false);

  @override
  Future<String?> ensureReady() async => notReady;
  @override
  Future<String?> find(
    String serviceUuid, {
    required Duration timeout,
    String? deviceId,
  }) async {
    finds++;
    wanted.add(deviceId);
    return present && (deviceId == null || deviceId == nearby) ? nearby : null;
  }

  @override
  Future<void> connect(String deviceId) async => connects++;
  @override
  Future<void> disconnect(String deviceId) async {}
  @override
  Stream<bool> connection(String deviceId) => _connection.stream;
  @override
  Future<int> requestMtu(String deviceId, int mtu) async => 23;
  @override
  Future<void> requestLowLatency(String deviceId) async {}
  @override
  Future<Stream<Uint8List>> subscribe(String d, String s, String c) async {
    if (missing.contains(c)) throw StateError('no such characteristic');
    return (chars[c] = StreamController<Uint8List>.broadcast()).stream;
  }

  /// A null read forces the link to wait for a status notification.
  Uint8List? statusValue = _status.encode();

  final missing = <String>{};

  bool readHangs = false;

  @override
  Future<Uint8List> read(String d, String s, String c) async {
    expect(c, SensorGatt.status);
    if (readHangs) await Completer<void>().future;
    return statusValue ?? (throw StateError('read failed'));
  }
}

Future<void> until(bool Function() test) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (!test()) {
    if (DateTime.now().isAfter(deadline)) fail('timed out');
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  group('BleSensorLink', () {
    const fast = Duration(milliseconds: 10);

    test('connects and decodes all three streams', () async {
      final ble = FakeBle();
      final link = BleSensorLink(ble, retryBase: fast);
      final tof = <TofFrame>[];
      final imu = <ImuSample>[];
      link.tofFrames.listen(tof.add);
      link.imuSamples.listen(imu.add);

      await link.connect();
      await until(() => link.state.value == LinkState.connected);

      final frame = TofFrame(
        seq: 4,
        cols: 8,
        rows: 8,
        zones: Uint8List.fromList(List.generate(64, (i) => i + 1)),
      );
      // MTU 23 splits the frame into four notifications.
      for (final p in frame.encode(maxPacketLength: 20)) {
        ble.notify(SensorGatt.tof, p);
      }
      ble.notify(
        SensorGatt.imu,
        const ImuSample(
          seq: 1,
          pitchDeg: -8,
          rollDeg: 0,
          headingDeg: 90,
          accelG: (0, 0, 1),
          gyroDps: 3,
        ).encode(),
      );
      ble.notify(SensorGatt.status, _status.encode());
      ble.notify(SensorGatt.imu, Uint8List.fromList([1, 2, 3]));
      await until(() => tof.isNotEmpty && imu.isNotEmpty);

      expect(tof.single.zones, frame.zones);
      expect(imu.single.headingDeg, 90);
      expect(link.status.value!.batteryPercent, 77);
      expect(
        ble.chars.keys,
        unorderedEquals([SensorGatt.status, SensorGatt.tof, SensorGatt.imu]),
      );
      link.dispose();
    });

    test('remembers its cane and ignores any other', () async {
      final ble = FakeBle()..nearby = 'my-cane';
      String? bound;
      final link = BleSensorLink(
        ble,
        retryBase: fast,
        boundDevice: () => bound,
        onBound: (id) => bound = id,
      );
      await link.connect();
      await until(() => link.state.value == LinkState.connected);
      expect(bound, 'my-cane');
      expect(ble.wanted.first, isNull);

      ble.nearby = 'other-cane';
      ble.drop();
      await until(() => link.error.value != null);
      expect(link.error.value, contains('Saved sensor not found'));
      expect(ble.wanted.last, 'my-cane');
      expect(ble.connects, 1);

      ble.nearby = 'my-cane';
      await until(() => link.state.value == LinkState.connected);
      expect(ble.connects, 2);
      link.dispose();
    });

    test('firmware for another protocol is reported and not used', () async {
      final ble = FakeBle()..statusValue = (_status.encode()..[0] = 1);
      final link = BleSensorLink(ble, retryBase: fast);
      await link.connect();
      await until(() => link.error.value != null);
      expect(link.error.value, contains('firmware mismatch'));
      expect(link.status.value, isNull);
      expect(link.state.value, isNot(LinkState.connected));
      expect(ble.chars.keys, [SensorGatt.status]);
      link.dispose();
    });

    test('readings wait until the unit reports its version', () async {
      final ble = FakeBle()..statusValue = null;
      final link = BleSensorLink(ble, retryBase: fast);
      await link.connect();
      await until(() => ble.chars.containsKey(SensorGatt.status));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(link.state.value, LinkState.connecting);
      expect(ble.chars.keys, [SensorGatt.status]);

      ble.notify(SensorGatt.status, _status.encode());
      await until(() => link.state.value == LinkState.connected);
      expect(ble.chars.keys, containsAll([SensorGatt.tof, SensorGatt.imu]));
      link.dispose();
    });

    test('a read that hangs does not hold up a status notification', () async {
      final ble = FakeBle()..readHangs = true;
      final link = BleSensorLink(ble, retryBase: fast);
      await link.connect();
      await until(() => ble.chars.containsKey(SensorGatt.status));
      ble.notify(SensorGatt.status, _status.encode());
      await until(() => link.state.value == LinkState.connected);
      link.dispose();
    });

    test('a read that hangs still runs into the deadline', () async {
      final ble = FakeBle()..readHangs = true;
      final link = BleSensorLink(
        ble,
        retryBase: fast,
        statusDeadline: const Duration(milliseconds: 30),
      );
      await link.connect();
      await until(() => link.error.value != null);
      expect(link.error.value, contains('firmware unknown'));
      link.dispose();
    });

    test('a unit that never reports its version is not used', () async {
      final ble = FakeBle()..statusValue = null;
      final link = BleSensorLink(
        ble,
        retryBase: fast,
        statusDeadline: const Duration(milliseconds: 30),
      );
      await link.connect();
      await until(() => link.error.value != null);
      expect(link.error.value, contains('firmware unknown'));
      expect(link.state.value, isNot(LinkState.connected));
      link.dispose();
    });

    test('reconnects by itself after a drop', () async {
      final ble = FakeBle();
      final link = BleSensorLink(ble, retryBase: fast);
      await link.connect();
      await until(() => link.state.value == LinkState.connected);
      ble.drop();
      await until(() => ble.connects == 2);
      await until(() => link.state.value == LinkState.connected);
      link.dispose();
    });

    test(
      'keeps looking for a cane that is switched off, and says why',
      () async {
        final ble = FakeBle()..present = false;
        final link = BleSensorLink(ble, retryBase: fast);
        await link.connect();
        await until(() => ble.finds >= 3);
        expect(link.error.value, contains('not found'));
        ble.present = true;
        await until(() => link.state.value == LinkState.connected);
        expect(link.error.value, isNull);
        link.dispose();
      },
    );

    test('reports Bluetooth being off in plain words', () async {
      final ble = FakeBle()..notReady = 'Bluetooth is off. Turn it on.';
      final link = BleSensorLink(ble, retryBase: fast);
      await link.connect();
      await until(() => link.error.value != null);
      expect(link.error.value, 'Bluetooth is off. Turn it on.');
      link.dispose();
    });

    test('disconnect followed by dispose does not throw', () async {
      final ble = FakeBle();
      final link = BleSensorLink(ble, retryBase: fast);
      await link.connect();
      await until(() => link.state.value == LinkState.connected);
      await link.disconnect();
      link.dispose();
    });

    test('stops trying once disconnected on purpose', () async {
      final ble = FakeBle()..present = false;
      final link = BleSensorLink(ble, retryBase: fast);
      await link.connect();
      await until(() => ble.finds >= 2);
      await link.disconnect();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final finds = ble.finds;
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(ble.finds, finds);
      expect(link.state.value, LinkState.disconnected);
      link.dispose();
    });
  });

  group('WsCameraLink against a local server', () {
    late HttpServer server;
    final sockets = <WebSocket>[];
    final received = <List<int>>[];

    List<int>? greeting;

    setUp(() async {
      sockets.clear();
      received.clear();
      greeting = [CameraWire.status, ..._status.encode()];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.transform(WebSocketTransformer()).listen((ws) {
        sockets.add(ws);
        ws.listen((m) => received.add(m as List<int>));
        final hello = greeting;
        if (hello != null) ws.add(hello);
      });
    });
    tearDown(() => server.close(force: true));

    WsCameraLink make() => WsCameraLink(
      uri: Uri.parse('ws://127.0.0.1:${server.port}/ws'),
      retryBase: const Duration(milliseconds: 20),
    );

    final jpeg = [0xff, 0xd8, 1, 2, 3, 4, 0xff, 0xd9];

    test('receives frames and status, sends haptics', () async {
      final link = make();
      final frames = <CameraFrame>[];
      link.frames.listen(frames.add);
      await link.connect();
      await until(
        () => sockets.isNotEmpty && link.state.value == LinkState.connected,
      );

      sockets.single.add([CameraWire.frame, 0x34, 0x12, 0x2c, 0x01, ...jpeg]);
      sockets.single.add([CameraWire.status, ..._status.encode()]);
      await until(() => frames.isNotEmpty && link.status.value != null);
      expect(frames.single.seq, 0x1234);
      expect(frames.single.ageMs, 300);
      expect(frames.single.jpeg, jpeg);
      expect(link.status.value!.firmwareLabel, '0.3.1');

      expect(
        await link.sendHaptics(
          const HapticCommand(right: 255, pattern: HapticPattern.alarm),
        ),
        isTrue,
      );
      await until(() => received.isNotEmpty);
      expect(received.single.first, CameraWire.haptic);
      expect(HapticCommand.decode(received.single.sublist(1))!.right, 255);

      final acks = <HapticAck>[];
      link.hapticAcks.listen(acks.add);
      sockets.single
        ..add([CameraWire.hapticAck, 5, 1])
        ..add([CameraWire.hapticAck, 6])
        ..add([CameraWire.hapticAck, 6, 0]);
      await until(() => acks.length == 2);
      expect([acks[0].seq, acks[0].accepted], [5, true]);
      expect([acks[1].seq, acks[1].accepted], [6, false]);
      link.dispose();
    });

    test('asks for a detail picture and decodes answers', () async {
      final link = make();
      final details = <DetailFrame>[];
      link.details.listen(details.add);
      expect(await link.requestDetail(9), isFalse);
      await link.connect();
      await until(
        () => sockets.isNotEmpty && link.state.value == LinkState.connected,
      );
      expect(await link.requestDetail(0x107), isTrue);
      await until(() => received.isNotEmpty);
      expect(received.single, [CameraWire.detailRequest, 7]);
      sockets.single
        ..add([
          CameraWire.detail,
          7,
          0x2c,
          0x01,
          0x20,
          0x03,
          0x58,
          0x02,
          ...jpeg,
        ])
        ..add([CameraWire.detail, 8])
        ..add([
          CameraWire.detail,
          9,
          0,
          0,
          0x20,
          0x03,
          0x58,
          0x02,
          0xff,
          0xd8,
          1,
          2,
        ]);
      await until(() => details.length == 3);
      expect(details[0].id, 7);
      expect(details[0].ageMs, 300);
      expect([details[0].width, details[0].height], [800, 600]);
      expect(details[0].jpeg, jpeg);
      expect(details[0].refused, isFalse);
      expect([details[1].id, details[1].refused], [8, true]);
      expect([details[2].id, details[2].refused], [9, true]);
      link.dispose();
    });

    test('firmware for another protocol is reported and not used', () async {
      greeting = [CameraWire.status, ..._status.encode()..[0] = 1];
      final link = make();
      final frames = <CameraFrame>[];
      link.frames.listen(frames.add);
      await link.connect();
      await until(() => sockets.isNotEmpty);
      sockets.first
        // This legacy frame omits the capture age.
        ..add([CameraWire.frame, 1, 0, ...jpeg])
        ..add([CameraWire.frame, 2, 0, 0, 0, ...jpeg]);
      await until(() => link.error.value != null);
      expect(link.error.value, contains('firmware mismatch'));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(frames, isEmpty);
      expect(link.state.value, isNot(LinkState.connected));
      expect(await link.sendHaptics(HapticCommand.silent), isFalse);
      link.dispose();
    });

    test(
      'pictures and commands wait until the unit reports its version',
      () async {
        greeting = null;
        final link = WsCameraLink(
          uri: Uri.parse('ws://127.0.0.1:${server.port}/ws'),
          retryBase: const Duration(milliseconds: 20),
          statusDeadline: const Duration(milliseconds: 200),
        );
        final frames = <CameraFrame>[];
        final acks = <HapticAck>[];
        link.frames.listen(frames.add);
        link.hapticAcks.listen(acks.add);
        await link.connect();
        await until(() => sockets.isNotEmpty);
        sockets.single
          ..add([CameraWire.frame, 1, 0, 0, 0, ...jpeg])
          ..add([CameraWire.hapticAck, 1, 1]);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(frames, isEmpty);
        expect(acks, isEmpty);
        expect(link.state.value, LinkState.connecting);
        expect(await link.sendHaptics(HapticCommand.silent), isFalse);

        sockets.single
          ..add([CameraWire.status, ..._status.encode()])
          ..add([CameraWire.frame, 2, 0, 0, 0, ...jpeg]);
        await until(() => frames.isNotEmpty);
        expect(frames.single.seq, 2);
        expect(link.state.value, LinkState.connected);
        link.dispose();
      },
    );

    test('a unit that never reports its version is dropped', () async {
      greeting = null;
      final link = WsCameraLink(
        uri: Uri.parse('ws://127.0.0.1:${server.port}/ws'),
        retryBase: const Duration(milliseconds: 20),
        statusDeadline: const Duration(milliseconds: 30),
      );
      await link.connect();
      await until(() => link.error.value != null);
      expect(link.error.value, contains('firmware unknown'));
      await until(() => sockets.length >= 2);
      expect(link.state.value, isNot(LinkState.connected));
      link.dispose();
    });

    test('drops truncated pictures and unknown messages', () async {
      final link = make();
      final frames = <CameraFrame>[];
      link.frames.listen(frames.add);
      await link.connect();
      await until(
        () => sockets.isNotEmpty && link.state.value == LinkState.connected,
      );
      sockets.single
        ..add([CameraWire.frame, 0, 0, 0, 0, 0xff, 0xd8, 1, 2])
        ..add([0x7f, 1, 2, 3])
        ..add(<int>[])
        ..add([CameraWire.status, 1, 2])
        ..add([CameraWire.frame, 1, 0, 0, 0, ...jpeg]);
      await until(() => frames.isNotEmpty);
      expect(frames.single.seq, 1);
      expect(link.status.value!.batteryPercent, 77);
      link.dispose();
    });

    test('reconnects when the unit restarts', () async {
      final link = make();
      await link.connect();
      await until(
        () => sockets.length == 1 && link.state.value == LinkState.connected,
      );
      await sockets.first.close();
      await until(() => sockets.length == 2);
      await until(() => link.state.value == LinkState.connected);
      link.dispose();
    });

    test('explains itself when the unit is unreachable', () async {
      final link = make();
      await server.close(force: true);
      await link.connect();
      await until(() => link.error.value != null);
      expect(link.error.value, contains('unreachable'));
      expect(await link.sendHaptics(HapticCommand.silent), isFalse);
      link.dispose();
    });

    test('a pairing change during a Wi-Fi join is not lost', () async {
      final joins = <Completer<String?>>[];
      final link = WsCameraLink(
        uri: Uri.parse('ws://127.0.0.1:${server.port}/ws'),
        retryBase: const Duration(milliseconds: 20),
        joinWifi: () {
          final join = Completer<String?>();
          joins.add(join);
          return join.future;
        },
      );
      await link.connect();
      await until(() => joins.length == 1);
      await link.disconnect();
      await link.connect();
      joins.first.complete(null);
      await until(() => joins.length == 2);
      expect(sockets, isEmpty);
      joins.last.complete(null);
      await until(() => link.state.value == LinkState.connected);
      link.dispose();
    });

    test('a failed Wi-Fi join is shown and retried', () async {
      var joins = 0;
      final link = WsCameraLink(
        uri: Uri.parse('ws://127.0.0.1:${server.port}/ws'),
        retryBase: const Duration(milliseconds: 20),
        joinWifi: () async =>
            ++joins < 3 ? 'Camera unit Wi-Fi not found.' : null,
      );
      await link.connect();
      await until(() => link.error.value == 'Camera unit Wi-Fi not found.');
      await until(() => link.state.value == LinkState.connected);
      expect(joins, 3);
      link.dispose();
    });
  });
}
