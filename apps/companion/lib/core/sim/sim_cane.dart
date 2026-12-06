import '../model/settings.dart';
import '../../l10n/copy.dart';

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';

import '../links/links.dart';
import '../perception/detection.dart';
import '../perception/geometry.dart';
import '../protocol/haptic_command.dart';
import '../protocol/imu_sample.dart';
import '../protocol/tof_frame.dart';
import '../protocol/unit_status.dart';
import 'sim_world.dart';

const tofSide = 8;

List<double?> renderTofZones(
  SimWorld world,
  CaneGeometry geometry, {
  required double pitchDeg,
  double rollDeg = 0,
  double yawDeg = 0,
  required double maxRange,
}) {
  final g = geometry;
  final out = List<double?>.filled(tofSide * tofSide, null);
  if (maxRange <= 0) return out;
  final stepH = g.tofHFovDeg / tofSide;
  final stepV = g.tofVFovDeg / tofSide;
  for (var r = 0; r < tofSide; r++) {
    for (var c = 0; c < tofSide; c++) {
      final az = ((c + 0.5) / tofSide - 0.5) * g.tofHFovDeg;
      final el = (0.5 - (r + 0.5) / tofSide) * g.tofVFovDeg;
      Vec3 ray(double da, double de) => rayDirection(
        azimuthDeg: az + da,
        elevationDeg: el + de,
        pitchDeg: pitchDeg,
        rollDeg: rollDeg,
        yawDeg: yawDeg,
      );
      final centre = ray(0, 0);
      var best = world.castRay(
        centre.x,
        centre.y,
        centre.z,
        g.sensorHeightM,
        maxRange,
        solids: false,
      );
      for (final da in const [-0.33, 0.0, 0.33]) {
        for (final de in const [-0.33, 0.0, 0.33]) {
          final d = ray(da * stepH, de * stepV);
          final hit = world.castRay(
            d.x,
            d.y,
            d.z,
            g.sensorHeightM,
            maxRange,
            ground: false,
          );
          if (hit != null && (best == null || hit < best)) best = hit;
        }
      }
      out[r * tofSide + c] = best;
    }
  }
  return out;
}

class SimCane {
  SimCane({
    SimScenario? scenario,
    this.geometry = const CaneGeometry(),
    this.connectDelay = const Duration(milliseconds: 900),
  }) : world = SimWorld(scenario ?? SimScenario.cityWalk) {
    sensor = _SimSensorLink(this);
    camera = _SimCameraLink(this);
  }

  final CaneGeometry geometry;
  final Duration connectDelay;
  SimWorld world;
  final _random = math.Random(7);

  late final _SimSensorLink _sensor;
  late final _SimCameraLink _camera;
  SensorLink get sensor => _sensor;
  set sensor(SensorLink value) => _sensor = value as _SimSensorLink;
  CameraLink get camera => _camera;
  set camera(CameraLink value) => _camera = value as _SimCameraLink;

  bool sensorPowered = true;
  bool cameraPowered = true;

  bool padDead = false;

  double tofRangeM = 3.4;

  double sweepAmplitudeDeg = 14;

  Duration detailDelay = const Duration(milliseconds: 700);
  double detailRangeM = 22;
  int detailRequests = 0;
  final _pendingDetails = <(int, Duration)>[];

  HapticCommand? pad;

  static const _tofEvery = Duration(microseconds: 66667);
  static const _imuEvery = Duration(milliseconds: 40);
  static const _frameEvery = Duration(milliseconds: 200);
  static const _statusEvery = Duration(seconds: 1);

  Duration? _now;
  Duration _nextTof = Duration.zero;
  Duration _nextImu = Duration.zero;
  Duration _nextFrame = Duration.zero;
  Duration _nextStatus = Duration.zero;
  int _tofSeq = 0;
  int _imuSeq = 0;
  int _frameSeq = 0;
  double _sweepPhase = 0;
  double _sweepDeg = 0;
  Duration? _dropAt;
  Duration? _pickUpAt;
  final _assembler = TofAssembler();

  double sensorBatteryPercent = 82;
  double cameraBatteryPercent = 64;

  void loadScenario(SimScenario scenario) {
    world = SimWorld(scenario)..caneDropped = world.caneDropped;
  }

  void dropCane() {
    if (world.caneDropped) return;
    world.caneDropped = true;
    _dropAt = _now;
    _pickUpAt = null;
  }

  void pickUpCane() {
    if (!world.caneDropped) return;
    world.caneDropped = false;
    _pickUpAt = _now;
    _dropAt = null;
  }

  void advance(Duration now) {
    final last = _now;
    _now = now;
    _sensor._tick(now, sensorPowered);
    _camera._tick(now, cameraPowered);
    if (last == null) {
      _nextTof = _nextImu = _nextFrame = _nextStatus = now;
      return;
    }
    final dt = ((now - last).inMicroseconds / 1e6).clamp(0.0, 0.25);
    world.advance(dt);

    if (!world.caneDropped && world.walkerSpeed > 0.2) {
      _sweepPhase += dt * 2 * math.pi * 0.85;
    }
    _sweepDeg = world.caneDropped
        ? 4
        : sweepAmplitudeDeg * math.sin(_sweepPhase);
    sensorBatteryPercent = math.max(0, sensorBatteryPercent - dt * 0.004);
    cameraBatteryPercent = math.max(0, cameraBatteryPercent - dt * 0.007);

    while (_nextImu <= now) {
      if (_sensor.isLive) _emitImu(_nextImu);
      _nextImu += _imuEvery;
    }
    while (_nextTof <= now) {
      if (_sensor.isLive) _emitTof();
      _nextTof += _tofEvery;
    }
    while (_nextFrame <= now) {
      // Match the camera firmware's stream pause during detail capture.
      if (_camera.isLive && _pendingDetails.isEmpty) _emitFrame();
      _nextFrame += _frameEvery;
    }
    while (_pendingDetails.isNotEmpty && _pendingDetails.first.$2 <= now) {
      final (id, _) = _pendingDetails.removeAt(0);
      if (!_camera.isLive || _camera._details.isClosed) continue;
      _camera._details.add(
        DetailFrame(
          id: id,
          ageMs: 60,
          width: 800,
          height: 600,
          annotations: _see(maxRangeM: detailRangeM),
        ),
      );
    }
    while (_nextStatus <= now) {
      if (_sensor.isLive) {
        _sensor._status.value = _roundTrip(
          UnitStatus(
            batteryPercent: sensorBatteryPercent.round(),
            charging: false,
            sensorOk: true,
            imuOk: true,
            hapticOk: false,
            hapticSupervised: false,
            phoneOwnsPad: false,
            lastHapticSeq: 0,
            firmware: (0, 3, 1),
            rateHz: 15,
            uptime: now,
          ),
        );
      }
      if (_camera.isLive) {
        _camera._status.value = _roundTrip(
          UnitStatus(
            batteryPercent: cameraBatteryPercent.round(),
            charging: false,
            sensorOk: true,
            imuOk: false,
            hapticOk: true,
            hapticSupervised: true,
            phoneOwnsPad: pad != null && !pad!.isSilent,
            lastHapticSeq: pad?.seq ?? 0,
            firmware: (0, 2, 0),
            rateHz: 5,
            uptime: now,
          ),
        );
      }
      _nextStatus += _statusEvery;
    }
  }

  UnitStatus _roundTrip(UnitStatus s) => UnitStatus.decode(s.encode())!;

  double _noise(double sigma) {
    final u =
        _random.nextDouble() + _random.nextDouble() + _random.nextDouble();
    return (u - 1.5) * 2 * sigma;
  }

  double get _pitchDeg => world.caneDropped
      ? -2
      : geometry.mountPitchDeg +
            1.2 *
                math.sin(_sweepPhase * 2.1) *
                (world.walkerSpeed > 0.2 ? 1 : 0);

  double get _rollDeg =>
      world.caneDropped ? 70 : 2 * math.sin(_sweepPhase + 0.6);

  void _emitImu(Duration at) {
    var accel = (_noise(0.015), _noise(0.015), 1 + _noise(0.02));
    var gyro = world.caneDropped
        ? 0.6 + _noise(0.3).abs()
        : world.walkerSpeed > 0.2
        ? (sweepAmplitudeDeg * 2 * math.pi * 0.85 * math.cos(_sweepPhase))
                  .abs() +
              6
        : 5 + _noise(1).abs();

    final dropAt = _dropAt;
    if (dropAt != null && at - dropAt < const Duration(milliseconds: 80)) {
      accel = (1.9, 0.8, 3.1);
      gyro = 240;
    }
    final pickUpAt = _pickUpAt;
    if (pickUpAt != null &&
        at - pickUpAt < const Duration(milliseconds: 1200)) {
      gyro = 90;
      accel = (0.2, 0.3, 1.2);
    }

    final sample = ImuSample(
      seq: _imuSeq++,
      pitchDeg: _pitchDeg + _noise(0.2),
      rollDeg: _rollDeg + _noise(0.2),
      headingDeg: 40 + _sweepDeg + _noise(0.3),
      accelG: accel,
      gyroDps: gyro,
    );
    _sensor._imu.add(ImuSample.decode(sample.encode())!);
  }

  void _emitTof() {
    final ranges = renderTofZones(
      world,
      geometry,
      pitchDeg: _pitchDeg,
      rollDeg: _rollDeg,
      yawDeg: _sweepDeg,
      maxRange: world.caneDropped ? 0 : tofRangeM,
    );
    final zones = Uint8List.fromList([
      for (final range in ranges)
        TofFrame.encodeRange(
          range == null ? null : range * (1 + _noise(0.012)) + _noise(0.008),
        ),
    ]);
    final frame = TofFrame(
      seq: _tofSeq++ & 0xff,
      cols: tofSide,
      rows: tofSide,
      zones: zones,
      ageMs: 12,
    );
    for (final packet in frame.encode(maxPacketLength: 20)) {
      final rebuilt = _assembler.add(packet);
      if (rebuilt != null) _sensor._tof.add(rebuilt);
    }
  }

  void _emitFrame() {
    _camera._frames.add(
      CameraFrame(
        seq: _frameSeq++ & 0xffff,
        annotations: _see(maxRangeM: 14),
        ageMs: 40,
      ),
    );
  }

  List<Detection> _see({required double maxRangeM}) {
    final g = geometry;
    final detections = <Detection>[];
    for (final o in world.objects) {
      final label = o.cameraLabel;
      if (label == null || world.caneDropped) continue;
      final dx = o.x - world.walkerX;
      final dy = o.y - world.walkerY;
      final d = math.sqrt(dx * dx + dy * dy);
      if (dy < 0.3 || d > maxRangeM) continue;
      final bearing = degrees(math.atan2(dx, dy)) - _sweepDeg;
      if (bearing.abs() > g.cameraHFovDeg / 2 - 4) continue;

      final height = hazardClasses[label]!.heightM;
      final angH = degrees(2 * math.atan(height / 2 / d)) * (1 + _noise(0.04));
      final angW = degrees(2 * math.atan(o.radius / d));
      final centreZ = height / 2;
      final elevation =
          degrees(math.atan2(centreZ - g.sensorHeightM, d)) - _pitchDeg;
      final u = 0.5 + bearing / g.cameraHFovDeg;
      final v = 0.5 - elevation / g.cameraVFovDeg;
      final w = angW / g.cameraHFovDeg;
      final h = angH / g.cameraVFovDeg;
      final box = Rect.fromLTRB(
        (u - w / 2).clamp(0.0, 1.0),
        (v - h / 2).clamp(0.0, 1.0),
        (u + w / 2).clamp(0.0, 1.0),
        (v + h / 2).clamp(0.0, 1.0),
      );
      if (box.width < 0.004 || box.height < 0.02) continue;
      detections.add(
        Detection(
          label: label,
          score: (0.92 - d * 0.025 + _noise(0.03)).clamp(0.3, 0.97),
          box: box,
        ),
      );
    }
    return detections;
  }

  void dispose() {
    _sensor.dispose();
    _camera.dispose();
  }
}

abstract class _SimLink {
  _SimLink(this.cane);
  final SimCane cane;

  final _state = ValueNotifier(LinkState.disconnected);
  final _status = ValueNotifier<UnitStatus?>(null);
  final _error = ValueNotifier<String?>(null);
  bool _wanted = false;
  Duration? _connectAt;

  ValueListenable<LinkState> get state => _state;
  ValueListenable<UnitStatus?> get status => _status;
  ValueListenable<String?> get error => _error;
  bool get isLive => _state.value == LinkState.connected;

  Future<void> connect() async {
    _wanted = true;
    _error.value = null;
  }

  Future<void> disconnect() async {
    _wanted = false;
    _connectAt = null;
    _state.value = LinkState.disconnected;
  }

  void _tick(Duration now, bool powered) {
    if (!_wanted || !powered) {
      if (_state.value != LinkState.disconnected) {
        _state.value = LinkState.disconnected;
      }
      _connectAt = null;
      return;
    }
    switch (_state.value) {
      case LinkState.disconnected:
        _state.value = LinkState.connecting;
        _connectAt = now + cane.connectDelay;
      case LinkState.connecting:
        if (now >= _connectAt!) _state.value = LinkState.connected;
      case LinkState.connected:
        break;
    }
  }
}

class _SimSensorLink extends _SimLink implements SensorLink {
  _SimSensorLink(super.cane);

  final _tof = StreamController<TofFrame>.broadcast(sync: true);
  final _imu = StreamController<ImuSample>.broadcast(sync: true);

  @override
  String get displayName => copyFor(AppLanguage.en).sensorUnit;

  @override
  Stream<TofFrame> get tofFrames => _tof.stream;
  @override
  Stream<ImuSample> get imuSamples => _imu.stream;

  @override
  void dispose() {
    _tof.close();
    _imu.close();
  }
}

class _SimCameraLink extends _SimLink implements CameraLink {
  _SimCameraLink(super.cane);

  final _frames = StreamController<CameraFrame>.broadcast(sync: true);
  final _details = StreamController<DetailFrame>.broadcast(sync: true);
  final _acks = StreamController<HapticAck>.broadcast(sync: true);

  @override
  Stream<DetailFrame> get details => _details.stream;
  @override
  Stream<HapticAck> get hapticAcks => _acks.stream;

  @override
  Future<bool> sendHaptics(HapticCommand command) async {
    if (!isLive) return false;
    if (cane.padDead) return true;
    cane.pad = HapticCommand.decode(command.encode());
    if (!_acks.isClosed) {
      _acks.add(
        HapticAck.decode(HapticAck(seq: command.seq, accepted: true).encode())!,
      );
    }
    return true;
  }

  @override
  Future<bool> requestDetail(int id) async {
    if (!isLive) return false;
    cane.detailRequests++;
    final now = cane._now ?? Duration.zero;
    if (cane._pendingDetails.isNotEmpty) {
      _details.add(DetailFrame(id: id & 0xff));
    } else {
      cane._pendingDetails.add((id & 0xff, now + cane.detailDelay));
    }
    return true;
  }

  @override
  String get displayName => copyFor(AppLanguage.en).cameraUnit;
  @override
  Stream<CameraFrame> get frames => _frames.stream;

  @override
  void dispose() {
    _frames.close();
    _details.close();
    _acks.close();
  }
}
