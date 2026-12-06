import '../model/settings.dart';
import '../../l10n/copy.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../protocol/imu_sample.dart';
import '../protocol/tof_frame.dart';
import '../protocol/unit_status.dart';
import 'links.dart';

abstract final class SensorGatt {
  static const service = 'c0de0001-7e57-4c4e-8a5e-5ca4e0000000';

  static const tof = 'c0de0002-7e57-4c4e-8a5e-5ca4e0000000';

  static const imu = 'c0de0003-7e57-4c4e-8a5e-5ca4e0000000';

  static const status = 'c0de0004-7e57-4c4e-8a5e-5ca4e0000000';
}

abstract class BleTransport {
  Future<String?> ensureReady();

  Future<String?> find(
    String serviceUuid, {
    required Duration timeout,
    String? deviceId,
  });

  Future<void> connect(String deviceId);
  Future<void> disconnect(String deviceId);

  Stream<bool> connection(String deviceId);

  Future<int> requestMtu(String deviceId, int mtu);

  Future<void> requestLowLatency(String deviceId);

  Future<Stream<Uint8List>> subscribe(
    String deviceId,
    String service,
    String characteristic,
  );

  Future<Uint8List> read(
    String deviceId,
    String service,
    String characteristic,
  );
}

class BleSensorLink implements SensorLink {
  BleSensorLink(
    this._ble, {
    this.retryBase = const Duration(seconds: 2),
    this.statusDeadline = const Duration(seconds: 3),
    this.boundDevice,
    this.onBound,
  });

  final BleTransport _ble;
  final Duration retryBase;

  final Duration statusDeadline;

  final String? Function()? boundDevice;

  final void Function(String deviceId)? onBound;

  final _state = ValueNotifier(LinkState.disconnected);
  final _status = ValueNotifier<UnitStatus?>(null);
  final _error = ValueNotifier<String?>(null);
  final _tof = StreamController<TofFrame>.broadcast();
  final _imu = StreamController<ImuSample>.broadcast();
  final _assembler = TofAssembler();
  final _watch = Stopwatch()..start();

  bool _wanted = false;
  bool _looping = false;
  bool _disposed = false;
  bool _incompatible = false;
  Completer<bool>? _versionKnown;
  String? _deviceId;
  Completer<void>? _dropped;
  final _subs = <StreamSubscription<void>>[];

  int _attempt = 0;

  @override
  String get displayName => copyFor(AppLanguage.en).sensorUnit;
  @override
  ValueListenable<LinkState> get state => _state;
  @override
  ValueListenable<UnitStatus?> get status => _status;
  @override
  ValueListenable<String?> get error => _error;
  @override
  Stream<TofFrame> get tofFrames => _tof.stream;
  @override
  Stream<ImuSample> get imuSamples => _imu.stream;

  @override
  Future<void> connect() async {
    _wanted = true;
    if (!_looping) unawaited(_loop());
  }

  @override
  Future<void> disconnect() async {
    _wanted = false;
    _attempt++;
    _signalDrop();
    await _close();
  }

  Future<void> _loop() async {
    _looping = true;
    var failures = 0;
    while (_wanted && !_disposed) {
      final attempt = _attempt;
      _set(LinkState.connecting);
      try {
        final problem = await _ble.ensureReady();
        if (problem != null) throw _LinkFailure(problem);
        final bound = boundDevice?.call();
        final id = await _ble.find(
          SensorGatt.service,
          timeout: const Duration(seconds: 12),
          deviceId: bound,
        );
        if (id == null) {
          throw _LinkFailure(
            bound == null
                ? copyFor(AppLanguage.en).sensorNotFound
                : copyFor(AppLanguage.en).boundSensorNotFound,
          );
        }
        if (!_wanted) break;
        if (attempt != _attempt) continue;
        await _open(id);
        failures = 0;
        _error.value = null;
        _set(LinkState.connected);
        if (bound == null) onBound?.call(id);
        await _dropped!.future;
      } on _LinkFailure catch (e) {
        _error.value = e.message;
      } catch (e) {
        _error.value = copyFor(AppLanguage.en).bluetoothRetry;
        debugPrint('Sensor link: $e');
      }
      await _close();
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

  Future<void> _open(String id) async {
    _deviceId = id;
    _assembler.reset();
    _incompatible = false;
    _status.value = null;
    final dropped = _dropped = Completer<void>();
    await _ble.connect(id);
    _stillOpening(id);
    _subs.add(
      _ble.connection(id).listen((up) {
        if (!up && !dropped.isCompleted) dropped.complete();
      }),
    );
    try {
      await _ble.requestMtu(id, 247);
    } catch (_) {}
    try {
      await _ble.requestLowLatency(id);
    } catch (_) {}
    Future<void> listen(String ch, void Function(Uint8List) onData) async {
      _stillOpening(id);
      final stream = await _ble.subscribe(id, SensorGatt.service, ch);
      _stillOpening(id);
      _subs.add(stream.listen(onData));
    }

    // Verify the firmware protocol before subscribing to readings. The handshake deadline covers both subscription and read.
    final versionKnown = _versionKnown = Completer<bool>();
    Future<bool> handshake() async {
      await listen(SensorGatt.status, _onStatus);
      // A notification can finish the handshake even if the read hangs.
      unawaited(
        _ble
            .read(id, SensorGatt.service, SensorGatt.status)
            .then(_onStatus, onError: (Object _) {}),
      );
      return versionKnown.future;
    }

    final compatible =
        await Future.any([
          handshake(),
          dropped.future.then<bool>(
            (_) => throw _LinkFailure(copyFor(AppLanguage.en).linkDisconnected),
          ),
        ]).timeout(
          statusDeadline,
          onTimeout: () =>
              throw _LinkFailure(copyFor(AppLanguage.en).sensorVersionMissing),
        );
    _stillOpening(id);
    if (!compatible) throw _LinkFailure(_mismatch);

    await listen(SensorGatt.tof, (bytes) {
      final frame = _assembler.add(bytes, now: _watch.elapsed);
      if (frame != null && !_tof.isClosed && !_incompatible) _tof.add(frame);
    });
    await listen(SensorGatt.imu, (bytes) {
      final sample = ImuSample.decode(bytes);
      if (sample != null && !_imu.isClosed && !_incompatible) _imu.add(sample);
    });
  }

  static final _mismatch = copyFor(AppLanguage.en).sensorVersionMismatch;

  void _onStatus(Uint8List bytes) {
    if (_disposed) return;
    final versionKnown = _versionKnown;
    if (UnitStatus.isOtherVersion(bytes)) {
      _incompatible = true;
      _error.value = _mismatch;
      if (versionKnown != null && !versionKnown.isCompleted) {
        versionKnown.complete(false);
      }
      return;
    }
    final status = UnitStatus.decode(bytes);
    if (status == null) return;
    _status.value = status;
    if (versionKnown != null && !versionKnown.isCompleted) {
      versionKnown.complete(true);
    }
  }

  Future<void> _close() async {
    final subs = [..._subs];
    _subs.clear();
    final id = _deviceId;
    _deviceId = null;
    for (final s in subs) {
      await s.cancel();
    }
    if (id != null) {
      try {
        await _ble.disconnect(id);
      } catch (_) {}
    }
    _set(LinkState.disconnected);
  }

  void _stillOpening(String id) {
    if (!_wanted || _disposed || _deviceId != id) {
      throw _LinkFailure(copyFor(AppLanguage.en).linkDisconnected);
    }
  }

  void _signalDrop() {
    final dropped = _dropped;
    if (dropped != null && !dropped.isCompleted) dropped.complete();
  }

  void _set(LinkState s) {
    if (!_disposed) _state.value = s;
  }

  @override
  void dispose() {
    _wanted = false;
    _disposed = true;
    _signalDrop();
    for (final s in [..._subs]) {
      s.cancel();
    }
    _subs.clear();
    _tof.close();
    _imu.close();
  }
}

class _LinkFailure implements Exception {
  const _LinkFailure(this.message);
  final String message;
}
