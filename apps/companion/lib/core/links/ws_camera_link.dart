import '../model/settings.dart';
import '../../l10n/copy.dart';

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../perception/detection.dart';
import '../protocol/haptic_command.dart';
import '../protocol/unit_status.dart';
import 'links.dart';

abstract final class CameraWire {
  static const frame = 0x01;
  static const frameHeader = 5;

  static const status = 0x02;

  static const haptic = 0x10;

  static const hapticAck = 0x11;

  static const detailRequest = 0x12;

  static const detail = 0x03;
  static const detailHeader = 8;

  static const defaultUri = 'ws://192.168.4.1/ws';
}

typedef WifiJoin = Future<String?> Function();

class WsCameraLink implements CameraLink {
  WsCameraLink({
    Uri? uri,
    this.joinWifi,
    this.retryBase = const Duration(seconds: 2),
    this.statusDeadline = const Duration(seconds: 3),
  }) : uri = uri ?? Uri.parse(CameraWire.defaultUri);

  final Uri uri;
  final WifiJoin? joinWifi;
  final Duration retryBase;

  final Duration statusDeadline;

  final _state = ValueNotifier(LinkState.disconnected);
  final _status = ValueNotifier<UnitStatus?>(null);
  final _error = ValueNotifier<String?>(null);
  final _frames = StreamController<CameraFrame>.broadcast();
  final _acks = StreamController<HapticAck>.broadcast();
  final _details = StreamController<DetailFrame>.broadcast();

  bool _wanted = false;
  bool _looping = false;
  bool _disposed = false;
  bool _incompatible = false;

  bool _compatible = false;
  WebSocket? _socket;

  int _attempt = 0;

  @override
  String get displayName => copyFor(AppLanguage.en).cameraUnit;
  @override
  ValueListenable<LinkState> get state => _state;
  @override
  ValueListenable<UnitStatus?> get status => _status;
  @override
  ValueListenable<String?> get error => _error;
  @override
  Stream<CameraFrame> get frames => _frames.stream;
  @override
  Stream<HapticAck> get hapticAcks => _acks.stream;
  @override
  Stream<DetailFrame> get details => _details.stream;

  @override
  Future<void> connect() async {
    _wanted = true;
    if (!_looping) unawaited(_loop());
  }

  @override
  Future<void> disconnect() async {
    _wanted = false;
    _attempt++;
    await _socket?.close();
  }

  Future<void> _loop() async {
    _looping = true;
    var failures = 0;
    while (_wanted && !_disposed) {
      final attempt = _attempt;
      _set(LinkState.connecting);
      try {
        final problem = await joinWifi?.call();
        if (!_wanted || _disposed) break;
        if (attempt != _attempt) continue;
        if (problem != null) {
          _error.value = problem;
        } else {
          final socket = await WebSocket.connect(uri.toString())
              .timeout(const Duration(seconds: 6));
          socket.pingInterval = const Duration(seconds: 2);
          if (!_wanted || _disposed) {
            await socket.close();
            break;
          }
          if (attempt != _attempt) {
            await socket.close();
            continue;
          }
          _socket = socket;
          _incompatible = false;
          _compatible = false;
          _status.value = null;
          final deadline = Timer(statusDeadline, () {
            if (_compatible || !identical(_socket, socket)) return;
            if (!_incompatible) {
              _error.value = copyFor(AppLanguage.en).cameraVersionMissing;
            }
            socket.close();
          });
          try {
            await for (final message in socket) {
              if (message is List<int>) _onMessage(message);
            }
          } finally {
            deadline.cancel();
          }
          if (_compatible) failures = 0;
          _compatible = false;
        }
      } on TimeoutException {
        _error.value = copyFor(AppLanguage.en).cameraNotAnswering;
      } on SocketException {
        _error.value = copyFor(AppLanguage.en).cameraNotReachable;
      } catch (e) {
        _error.value = copyFor(AppLanguage.en).cameraRetry;
        debugPrint('Camera link: $e');
      }
      _socket = null;
      _set(LinkState.disconnected);
      if (!_wanted || _disposed) break;
      if (attempt != _attempt) continue;
      failures++;
      final wait = retryBase * (1 << (failures - 1).clamp(0, 3));
      await Future<void>.delayed(
        wait > const Duration(seconds: 10) ? const Duration(seconds: 10) : wait,
      );
    }
    _looping = false;
  }

  void _onMessage(List<int> message) {
    if (message.isEmpty || _disposed) return;
    final bytes = message is Uint8List ? message : Uint8List.fromList(message);
    switch (bytes[0]) {
      case CameraWire.frame:
        const header = CameraWire.frameHeader;
        if (bytes.length < header + 4 || _frames.isClosed || !_compatible) {
          return;
        }
        final jpeg = Uint8List.sublistView(bytes, header);
        final ok =
            jpeg[0] == 0xff &&
            jpeg[1] == 0xd8 &&
            jpeg[jpeg.length - 2] == 0xff &&
            jpeg[jpeg.length - 1] == 0xd9;
        if (ok) {
          _frames.add(
            CameraFrame(
              seq: bytes[1] | bytes[2] << 8,
              ageMs: bytes[3] | bytes[4] << 8,
              jpeg: jpeg,
            ),
          );
        }
      case CameraWire.status:
        final report = bytes.sublist(1);
        if (UnitStatus.isOtherVersion(report)) {
          _incompatible = true;
          _compatible = false;
          _error.value = copyFor(AppLanguage.en).cameraVersionMismatch;
          _set(LinkState.connecting);
          _socket?.close();
          return;
        }
        final status = UnitStatus.decode(report);
        if (status == null) return;
        _status.value = status;
        if (!_compatible && !_incompatible) {
          _compatible = true;
          _error.value = null;
          _set(LinkState.connected);
        }
      case CameraWire.detail:
        if (_details.isClosed || !_compatible || bytes.length < 2) return;
        if (bytes.length == 2) {
          _details.add(DetailFrame(id: bytes[1]));
          return;
        }
        const header = CameraWire.detailHeader;
        if (bytes.length < header + 4) return;
        final jpeg = Uint8List.sublistView(bytes, header);
        final ok =
            jpeg[0] == 0xff &&
            jpeg[1] == 0xd8 &&
            jpeg[jpeg.length - 2] == 0xff &&
            jpeg[jpeg.length - 1] == 0xd9;
        _details.add(
          ok
              ? DetailFrame(
                  id: bytes[1],
                  ageMs: bytes[2] | bytes[3] << 8,
                  width: bytes[4] | bytes[5] << 8,
                  height: bytes[6] | bytes[7] << 8,
                  jpeg: jpeg,
                )
              : DetailFrame(id: bytes[1]),
        );
      case CameraWire.hapticAck:
        final ack = HapticAck.decode(bytes.sublist(1));
        if (ack != null && !_acks.isClosed && _compatible) _acks.add(ack);
    }
  }

  void _set(LinkState s) {
    if (!_disposed) _state.value = s;
  }

  @override
  Future<bool> sendHaptics(HapticCommand command) async {
    final socket = _socket;
    if (socket == null || socket.readyState != WebSocket.open || !_compatible) {
      return false;
    }
    try {
      socket.add([CameraWire.haptic, ...command.encode()]);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestDetail(int id) async {
    final socket = _socket;
    if (socket == null || socket.readyState != WebSocket.open || !_compatible) {
      return false;
    }
    try {
      socket.add([CameraWire.detailRequest, id & 0xff]);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {
    _wanted = false;
    _disposed = true;
    _socket?.close();
    _frames.close();
    _acks.close();
    _details.close();
  }
}
