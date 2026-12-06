import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/guidance/engine.dart';
import '../core/guidance/probe.dart';
import '../core/links/links.dart';
import '../core/model/events.dart';
import '../core/model/pairing.dart';
import '../core/model/settings.dart';
import '../core/perception/detection.dart';
import '../core/perception/geometry.dart';
import '../core/services/outputs.dart';
import '../core/sim/sim_cane.dart';

abstract class SettingsStore {
  Future<CaneSettings> load();
  Future<void> save(CaneSettings settings);
}

class MemorySettingsStore implements SettingsStore {
  MemorySettingsStore([this.value = const CaneSettings()]);
  CaneSettings value;
  @override
  Future<CaneSettings> load() async => value;
  @override
  Future<void> save(CaneSettings settings) async => value = settings;
}

abstract class PairingStore {
  Future<CanePairing> load();
  Future<void> save(CanePairing pairing);
}

class MemoryPairingStore implements PairingStore {
  MemoryPairingStore([this.value = const CanePairing()]);
  CanePairing value;
  @override
  Future<CanePairing> load() async => value;
  @override
  Future<void> save(CanePairing pairing) async => value = pairing;
}

abstract class PairingAccess {
  CanePairing get pairing;
  void bindSensor(String deviceId);
}

class Services {
  Services({
    SpeechOutput? speech,
    PhoneHaptics? phoneHaptics,
    EmergencyDispatcher? dispatcher,
    this.detector,
    this.modelDetector,
    this.phoneCameraLink,
    this.sensorLink,
    this.cameraLink,
    this.onGuidanceChanged,
    this.onLanguageChanged,
    this.probe,
    PairingStore? pairingStore,
    this.hardwareGeometry = CaneGeometry.caneTip,
  }) : speech = speech ?? SilentSpeech(),
       phoneHaptics = phoneHaptics ?? NoPhoneHaptics(),
       dispatcher = dispatcher ?? NoDispatcher(),
       pairingStore = pairingStore ?? MemoryPairingStore();

  final SpeechOutput speech;
  final PhoneHaptics phoneHaptics;
  final EmergencyDispatcher dispatcher;

  final ObjectDetector Function()? detector;
  final ObjectDetector Function(VisionModel model)? modelDetector;

  final CameraLink Function(int longestSide)? phoneCameraLink;
  final SensorLink Function(PairingAccess pairing)? sensorLink;
  final CameraLink Function(PairingAccess pairing)? cameraLink;
  final PairingStore pairingStore;

  final void Function(bool running)? onGuidanceChanged;
  final void Function(AppLanguage language)? onLanguageChanged;

  /// Telemetry records real cane readings only.
  final GuidanceProbe? probe;

  final CaneGeometry hardwareGeometry;
}

class AppController extends ChangeNotifier implements PairingAccess {
  AppController({
    required this.store,
    required this.services,
    required CaneSettings settings,
    CanePairing pairing = const CanePairing(),
    this.autoTick = true,
    this.wallClock,
    // ignore: prefer_initializing_formals
  }) : _settings = settings,
       // ignore: prefer_initializing_formals
       _pairing = pairing {
    services.onLanguageChanged?.call(settings.language);
    _build();
  }

  final SettingsStore store;
  final Services services;

  final bool autoTick;
  final DateTime Function()? wallClock;

  static const tickEvery = Duration(milliseconds: 66);

  CaneSettings _settings;
  CanePairing _pairing;
  late GuidanceEngine _engine;
  SimCane? _sim;
  SensorLink? _sensor;
  CameraLink? _camera;
  ObjectDetector? _detector;
  Timer? _timer;
  final _watch = Stopwatch()..start();
  Duration _manualTime = Duration.zero;
  bool _wasRunning = false;
  bool _phoneCamera = false;

  bool get usingPhoneCamera => _phoneCamera;

  CaneSettings get settings => _settings;
  @override
  CanePairing get pairing => _pairing;
  GuidanceEngine get engine => _engine;

  SimCane? get sim => _sim;

  Duration get _now => autoTick ? _watch.elapsed : _manualTime;

  void _build() {
    final demo =
        (_settings.demoMode && !_phoneCamera) ||
        services.sensorLink == null ||
        services.cameraLink == null;
    if (demo) {
      final sim = SimCane();
      _sim = sim;
      _sensor = sim.sensor;
      _camera = sim.camera;
    } else {
      _sim = null;
      _sensor = services.sensorLink!(this);
      _camera = _phoneCamera
          ? services.phoneCameraLink!(_settings.visionModel.inputSize)
          : services.cameraLink!(this);
      _detector ??=
          services.modelDetector?.call(_settings.visionModel) ??
          services.detector?.call();
    }
    _engine = GuidanceEngine(
      sensor: _sensor!,
      camera: _camera!,
      settings: _settings,
      speech: services.speech,
      phoneHaptics: services.phoneHaptics,
      dispatcher: services.dispatcher,
      detector: demo ? null : _detector,
      geometry: demo
          ? const CaneGeometry()
          : _phoneCamera
          ? services.hardwareGeometry.withCameraFov(60, 75)
          : services.hardwareGeometry,
      clock: () => _now,
      wallClock: wallClock,
      probe: demo ? null : services.probe,
      onSweepCalibrated: (c) => scheduleMicrotask(
        () => update((s) => s.copyWith(sweepCalibration: c)),
      ),
    );
    _engine.addListener(_onEngine);
    if (_phoneCamera && !demo) {
      final camera = _camera!;
      final sensor = _sensor!;
      unawaited(
        camera.connect().then((_) {
          if (identical(_camera, camera) && identical(_sensor, sensor)) {
            unawaited(sensor.connect());
          }
        }),
      );
    } else {
      _sensor!.connect();
      _camera!.connect();
    }
    if (autoTick) {
      _timer ??= Timer.periodic(tickEvery, (_) => tick());
    }
  }

  void _teardown() {
    _engine.removeListener(_onEngine);
    _engine.dispose();
    _sensor?.disconnect();
    _camera?.disconnect();
    _sensor?.dispose();
    _camera?.dispose();
    _sensor = null;
    _camera = null;
    _sim = null;
  }

  void _onEngine() {
    final active = _engine.running || _engine.emergency is! NoEmergency;
    if (active != _wasRunning) {
      _wasRunning = active;
      services.onGuidanceChanged?.call(active);
    }
  }

  void tick([Duration advance = Duration.zero]) {
    _manualTime += advance;
    _sim?.advance(_now);
    _engine.step();
  }

  void update(CaneSettings Function(CaneSettings) change) {
    final next = change(_settings);
    final modelChanged = next.visionModel != _settings.visionModel;
    final rebuild = next.demoMode != _settings.demoMode || modelChanged;
    if (rebuild && _engine.emergency is! NoEmergency) return;
    if (next.language != _settings.language) {
      services.onLanguageChanged?.call(next.language);
    }
    if (next.hasEmergencyContact && !_settings.hasEmergencyContact) {
      unawaited(services.dispatcher.prepare());
    }
    _settings = next;
    unawaited(store.save(next));
    if (rebuild) {
      if (next.demoMode) _phoneCamera = false;
      _rebuildEngine(disposeDetector: modelChanged);
    } else {
      _engine.updateSettings(next);
    }
    notifyListeners();
  }

  void selectPhoneCamera(bool enabled) {
    if (services.phoneCameraLink == null || _engine.emergency is! NoEmergency) {
      return;
    }
    if (_phoneCamera == enabled && !_settings.demoMode) {
      _restart(_camera);
      return;
    }
    _phoneCamera = enabled;
    _settings = _settings.copyWith(demoMode: false);
    unawaited(store.save(_settings));
    _rebuildEngine();
    notifyListeners();
  }

  void _rebuildEngine({bool disposeDetector = false}) {
    final wasRunning = _engine.running;
    _teardown();
    if (disposeDetector) {
      unawaited(_detector?.dispose());
      _detector = null;
    }
    _build();
    if (wasRunning) services.onGuidanceChanged?.call(false);
    _wasRunning = false;
  }

  void updatePairing(CanePairing Function(CanePairing) change) {
    final next = change(_pairing);
    if (next == _pairing) return;
    final previous = _pairing;
    _pairing = next;
    unawaited(services.pairingStore.save(next));
    if (_sim == null) {
      if (next.sensorDeviceId != previous.sensorDeviceId) _restart(_sensor);
      if (next.cameraSsid != previous.cameraSsid ||
          next.cameraPassphrase != previous.cameraPassphrase) {
        _restart(_camera);
      }
    }
    notifyListeners();
  }

  @override
  void bindSensor(String deviceId) {
    if (_pairing.sensorDeviceId == deviceId) return;
    _pairing = _pairing.withSensor(deviceId);
    unawaited(services.pairingStore.save(_pairing));
    notifyListeners();
  }

  void _restart(UnitLink? link) {
    if (link == null) return;
    unawaited(link.disconnect().then((_) => link.connect()));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _teardown();
    _detector?.dispose();
    super.dispose();
  }
}
