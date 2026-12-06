import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/links/ble_sensor_link.dart';
import 'package:naedim/core/links/ws_camera_link.dart';
import 'package:naedim/core/protocol/haptic_command.dart';

import 'repo.dart';

/// Serialize writes and ticks so each caller receives its own bridge reply.
class FirmwareBench {
  FirmwareBench._(this.process) {
    lines = StreamIterator(
      process.stdout.transform(utf8.decoder).transform(const LineSplitter()),
    );
    process.stderr.transform(utf8.decoder).listen(errors.write);
  }

  static Future<FirmwareBench> start(String board) async => FirmwareBench._(
    await Process.start(outFile('native/firmware_bridge').path, [board]),
  );

  final Process process;
  late final StreamIterator<String> lines;
  final errors = StringBuffer();
  Future<void> _pending = Future.value();
  Map<String, dynamic> last = {};

  Future<Map<String, dynamic>> call(String command) {
    final done = Completer<Map<String, dynamic>>();
    _pending = _pending.then((_) async {
      try {
        process.stdin.writeln(command);
        await process.stdin.flush();
        if (!await lines.moveNext().timeout(const Duration(seconds: 5))) {
          throw StateError('firmware closed during $command: $errors');
        }
        last = jsonDecode(lines.current) as Map<String, dynamic>;
        done.complete(last);
      } catch (error, stack) {
        done.completeError(error, stack);
      }
    });
    return done.future;
  }

  Future<Map<String, dynamic>> send(List<int> bytes) => call(
    'haptic ${bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join()}',
  );

  Future<Map<String, dynamic>> sample(List<int> zones) => call(
    'sample ${zones.map((b) => b.toRadixString(16).padLeft(2, '0')).join()}',
  );

  Future<void> close() async {
    await _pending;
    await process.stdin.close();
    final code = await process.exitCode.timeout(
      const Duration(seconds: 5),
      onTimeout: () {
        process.kill();
        return -1;
      },
    );
    await lines.cancel();
    if (code != 0) throw StateError('firmware exit $code: $errors');
  }
}

/// Only the radio is simulated. The phone exchanges packets with the real Nano sketch handler.
class FirmwareBle implements BleTransport {
  FirmwareBle(this.board);
  final FirmwareBench board;
  final chars = <String, StreamController<Uint8List>>{};
  final changes = StreamController<bool>.broadcast(sync: true);

  void publish(Map<String, dynamic> reply) {
    for (final notification in reply['notifications'] as List) {
      chars[notification['characteristic']]?.add(
        Uint8List.fromList((notification['bytes'] as List).cast<int>()),
      );
    }
  }

  @override
  Future<String?> ensureReady() async => null;
  @override
  Future<String?> find(
    String serviceUuid, {
    required Duration timeout,
    String? deviceId,
  }) async {
    expect(serviceUuid, SensorGatt.service);
    return 'native-nano';
  }

  @override
  Future<void> connect(String deviceId) async =>
      publish(await board.call('connect'));
  @override
  Future<void> disconnect(String deviceId) async =>
      publish(await board.call('disconnect'));
  @override
  Stream<bool> connection(String deviceId) => changes.stream;
  @override
  Future<int> requestMtu(String deviceId, int mtu) async => 23;
  @override
  Future<void> requestLowLatency(String deviceId) async {}
  @override
  Future<Stream<Uint8List>> subscribe(String d, String s, String c) async {
    expect(s, SensorGatt.service);
    return (chars[c] = StreamController<Uint8List>.broadcast(
      sync: true,
    )).stream;
  }

  /// Use the status appended to replies for the readable BLE characteristic.
  @override
  Future<Uint8List> read(String d, String s, String c) async {
    expect(c, SensorGatt.status);
    final reply = await board.call('inspect');
    publish(reply);
    return Uint8List.fromList((reply['status'] as List).cast<int>());
  }

  Future<void> close() async {
    await changes.close();
    for (final stream in chars.values) {
      await stream.close();
    }
  }
}

/// A local WebSocket connects the phone to the production camera controller through the bridge.
class CameraServer {
  CameraServer(this.board);
  final FirmwareBench board;
  late HttpServer server;
  final sockets = <WebSocket>[];
  final sent = <List<int>>[];
  final received = <Future<void>>[];
  final failures = <Object>[];
  final jpeg = contract('fixtures/camera_scene.jpg').readAsBytesSync();
  int sequence = 0;

  int captureAgeMs = 60;

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.transform(WebSocketTransformer()).listen((socket) {
      sockets.add(socket);
      received.add(
        board.call('inspect').then((reply) {
          socket.add([
            CameraWire.status,
            ...(reply['status'] as List).cast<int>(),
          ]);
        }),
      );
      socket.listen((message) {
        received.add(
          _command(message).catchError((Object error) {
            failures.add(error);
          }),
        );
      });
    });
  }

  Future<void> _command(dynamic message) async {
    final bytes = (message as List).cast<int>();
    expect(bytes.length, 7);
    expect(bytes.first, CameraWire.haptic);
    sent.add(bytes.sublist(1));
    final reply = await board.send(bytes.sublist(1));
    expect(reply['accepted'], isTrue, reason: 'Camera rejected phone command');
    for (final socket in sockets) {
      if (socket.readyState != WebSocket.open) continue;
      socket.add([
        CameraWire.hapticAck,
        bytes[6],
        reply['accepted'] == true ? 1 : 0,
      ]);
    }
  }

  Uri get uri => Uri.parse('ws://127.0.0.1:${server.port}/ws');

  void frame(Map<String, dynamic> reply) {
    final seq = sequence++ & 0xffff;
    for (final socket in sockets) {
      if (socket.readyState != WebSocket.open) continue;
      socket.add([
        CameraWire.frame,
        seq & 255,
        seq >> 8,
        captureAgeMs,
        0,
        ...jpeg,
      ]);
      socket.add([CameraWire.status, ...(reply['status'] as List).cast<int>()]);
    }
  }

  Future<void> drain() async {
    await Future.wait(received);
    expect(failures, isEmpty);
  }

  Future<void> close() async {
    for (final socket in sockets) {
      await socket.close();
    }
    await server.close(force: true);
    await drain();
  }
}

Future<void> until(bool Function() predicate, String reason) async {
  final end = DateTime.now().add(const Duration(seconds: 5));
  while (!predicate()) {
    if (DateTime.now().isAfter(end)) fail(reason);
    await Future<void>.delayed(const Duration(milliseconds: 2));
  }
}

Future<void> flushEvents() =>
    Future<void>.delayed(const Duration(milliseconds: 2));

class BenchTrace {
  BenchTrace(String name) {
    file = outFile('system/$name.jsonl');
    file.parent.createSync(recursive: true);
    file.writeAsStringSync('');
  }
  late final File file;

  void checkpoint(String name, Map<String, Object?> data) {
    file.writeAsStringSync(
      '${jsonEncode({'checkpoint': name, ...data})}\n',
      mode: FileMode.append,
    );
    stdout.writeln('BENCH $name: ${jsonEncode(data)}');
  }
}

HapticCommand command(List<int> bytes) => HapticCommand.decode(bytes)!;
