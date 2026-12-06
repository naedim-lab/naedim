import '../../l10n/copy.dart';

import 'dart:async';
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';

import '../links/links.dart';
import '../model/events.dart';
import '../model/hazard.dart';
import '../model/settings.dart';
import '../perception/detection.dart';
import '../perception/fall_detector.dart';
import '../perception/geometry.dart';
import '../perception/motion.dart';
import '../perception/tof_analyzer.dart';
import '../protocol/haptic_command.dart';
import '../protocol/imu_sample.dart';
import '../protocol/tof_frame.dart';
import '../protocol/unit_status.dart';
import '../services/outputs.dart';
import 'announcer.dart';
import 'look_ahead.dart';
import 'phrases.dart';
import 'policy.dart';
import 'probe.dart';
import 'tracker.dart';

typedef Clock = Duration Function();

enum PadRouteState { unreachable, untested, confirmed, failed, faulted }

enum VisionState { unavailable, starting, working, slow, failed }

class _PadRoute {
  _PadRoute(this.link);
  final CameraLink link;

  int? awaitingSeq;
  Duration? awaitingSince;
  bool confirmed = false;
  Duration? failedAt;
  bool failureSpoken = false;
  bool wasFaulted = false;
  bool faultSpoken = false;

  final outstanding = <int, Duration>{};

  final waiters = <int, Completer<bool>>{};

  bool get connected => link.state.value == LinkState.connected;
  bool get failed => failedAt != null;
  bool get faulted => link.status.value?.driverHealth == DriverHealth.faulted;

  void expect(int seq, Duration now) {
    if (awaitingSeq != null) return;
    awaitingSeq = seq;
    awaitingSince = now;
  }

  void register(int seq, Duration answerBy) =>
      outstanding[seq & 0xff] = answerBy;

  bool claim(int seq, Duration now) {
    outstanding.removeWhere((_, answerBy) => now > answerBy);
    return outstanding.remove(seq & 0xff) != null;
  }

  void settle() {
    awaitingSeq = null;
    awaitingSince = null;
  }

  void reset() {
    settle();
    confirmed = false;
    failedAt = null;
    failureSpoken = false;
    faultSpoken = false;
    outstanding.clear();
    for (final waiter in waiters.values) {
      if (!waiter.isCompleted) waiter.complete(false);
    }
    waiters.clear();
  }
}

class _SequenceGate {
  _SequenceGate(this.bits);
  final int bits;

  int get _mask => (1 << bits) - 1;
  int get _half => 1 << (bits - 1);

  static const _resyncStep = 8;
  static const _resyncWithin = Duration(seconds: 1);

  int? _last;
  Duration? _lastAt;
  int? _candidate;
  Duration? _candidateAt;

  int? get last => _last;

  bool accept(int seq, Duration now, {required Duration resyncAfter}) {
    seq &= _mask;
    final last = _last;
    final lastAt = _lastAt;
    if (last != null && lastAt != null && now - lastAt > resyncAfter) {
      final candidate = _candidate;
      final candidateAt = _candidateAt;
      _candidate = seq;
      _candidateAt = now;
      if (candidate == null || candidateAt == null) return false;
      if (now - candidateAt > _resyncWithin) return false;
      final step = (seq - candidate) & _mask;
      if (step == 0 || step > _resyncStep) return false;
    } else if (last != null) {
      final step = (seq - last) & _mask;
      if (step == 0 || step >= _half) return false;
    }
    _last = seq;
    _lastAt = now;
    _candidate = null;
    _candidateAt = null;
    return true;
  }

  void reset() {
    _last = null;
    _lastAt = null;
    _candidate = null;
    _candidateAt = null;
  }
}

class GuidanceEngine extends ChangeNotifier {
  GuidanceEngine({
    required this.sensor,
    required this.camera,
    required CaneSettings settings,
    SpeechOutput? speech,
    PhoneHaptics? phoneHaptics,
    EmergencyDispatcher? dispatcher,
    this.detector,
    this.geometry = const CaneGeometry(),
    Clock? clock,
    DateTime Function()? wallClock,
    this.onSweepCalibrated,
    this.probe,
  }) : _settings = settings,
       _speech = speech ?? SilentSpeech(),
       _phoneHaptics = phoneHaptics ?? NoPhoneHaptics(),
       _dispatcher = dispatcher ?? NoDispatcher(),
       _clock = clock ?? _stopwatchClock(),
       _wallClock = wallClock ?? DateTime.now {
    _applyGeometry();
    _motion.calibration = settings.sweepCalibration;
    _subs = [
      sensor.tofFrames.listen(_onTof),
      sensor.imuSamples.listen(_onImu),
      camera.frames.listen(_onFrame),
      camera.details.listen(_onDetail),
      camera.hapticAcks.listen((ack) => _onAck(_cameraRoute, ack)),
    ];
    sensor.state.addListener(_onSensorLink);
    camera.state.addListener(_onCameraLink);
    _speech.setLanguage(settings.language);
    _speech.setRate(settings.speechRate);
  }

  static Clock _stopwatchClock() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  AppLocalizations get copy => copyFor(_settings.language);

  final SensorLink sensor;
  final CameraLink camera;
  final ObjectDetector? detector;

  final CaneGeometry geometry;
  final SpeechOutput _speech;
  final PhoneHaptics _phoneHaptics;
  final EmergencyDispatcher _dispatcher;
  final Clock _clock;
  final DateTime Function() _wallClock;
  late final List<StreamSubscription<void>> _subs;

  static const _tofStaleAfter = Duration(milliseconds: 300);
  static const _cameraStaleAfter = Duration(milliseconds: 700);
  static const _sensorDeadAfter = Duration(milliseconds: 1500);
  static const _cameraDeadAfter = Duration(milliseconds: 2500);
  static const _resendEvery = Duration(milliseconds: 200);
  static const _maxEvents = 200;

  static const _ackDeadline = Duration(milliseconds: 250);
  static const _padTestDeadline = Duration(milliseconds: 400);

  static const _routeFailureSpokenAfter = Duration(seconds: 2);

  static const _inferenceDeadline = Duration(seconds: 3);
  static const _inferenceFailuresAllowed = 3;

  static const _visionStaleAfter = Duration(milliseconds: 1500);

  static const _imuMatchWithin = Duration(milliseconds: 100);

  CaneSettings _settings;
  late TofAnalyzer _analyzer;
  late CameraProjector _projector;
  late HazardTracker _tracker;
  final _policy = const AlertPolicy();
  final _composer = const HapticComposer();
  final _announcer = Announcer();
  final _sweep = SweepTracker();
  final _fall = FallDetector();
  final _motion = MotionAnalyzer();
  MotionState _motionWas = MotionState.unknown;
  bool? _lastMagCalibrated;

  MotionEstimate get motion => _motion.currentAt(_clock());

  double? get baselineDeg => _motion.baselineDeg;

  double get wideThresholdDeg => _motion.wideThresholdDeg(
    staying: motion.state == MotionState.wideSweeping,
  );

  SweepStroke? _lastStroke;

  SweepStroke? get lastStroke => _lastStroke;

  bool get imuAlive => _alive(sensor, _imuAt, _sensorDeadAfter);

  double? get sweepOffsetDeg => imuAlive ? _sweep.offsetDeg : null;

  int _imuCount = 0;

  int get imuCount => _imuCount;

  int get imuGapCount => _motion.breaks;

  final GuidanceProbe? probe;

  final void Function(SweepCalibration)? onSweepCalibrated;

  static const _lookAheadDeadline = Duration(milliseconds: 2500);

  static const _lookAheadEvery = Duration(seconds: 8);

  static const _probeAfter = Duration(seconds: 2);

  static const streamCrop = Rect.fromLTWH(0.25, 0.2, 0.5, 0.6);

  Rect? get activeStreamCrop =>
      geometry.cameraHFovDeg > 100 ? streamCrop : null;

  Duration? _lookAheadAt;
  Duration? _lastLookAhead;
  int _detailId = 0;
  int? _awaitingDetail;
  (DetailFrame, Duration)? _pendingDetail;
  List<Observation>? _farSightings;
  bool _detailDone = false;
  bool _detailChecked = false;
  bool _caveatSaid = false;
  String? _lastLookAheadText;

  final _lookedAheadFor = <int>{};

  Duration? _lookAheadSpeechUntil;

  bool get cameraOrientationKnown => _orientationAt(_clock()) != null;

  bool get lookingAhead => _lookAheadAt != null;

  String? get lastLookAhead => _lastLookAheadText;

  static const _calibrationStepLimit = Duration(seconds: 25);
  SweepCalibrator? _calibrator;
  Duration? _calibrationStepAt;

  SweepCalibrator? get calibration => _calibrator;
  bool get calibrating =>
      _calibrator?.step == CalibrationStep.usual ||
      _calibrator?.step == CalibrationStep.wide;

  TofFrame? _tof;
  Duration? _tofAt;
  bool _tofDirty = false;
  ImuSample? _imu;
  Duration? _imuAt;
  Duration? _frameAt;

  final _imuHistory = <(Duration, ImuSample, double)>[];

  final _tofSeq = _SequenceGate(8);
  final _imuSeq = _SequenceGate(8);
  final _frameSeq = _SequenceGate(16);

  (List<Detection>, Duration, double, bool)? _pendingDetections;
  bool _detecting = false;
  Duration? _detectStartedAt;

  int _detectRun = 0;
  int _detectFailures = 0;
  bool _visionFailed = false;
  bool _cameraLossWasVision = false;
  VisionState _visionWas = VisionState.unavailable;

  Duration? _visionGraceFrom;

  Duration? _usableAt;

  bool _detectorResetting = false;
  Duration? _detectorResetFailedAt;

  late final _cameraRoute = _PadRoute(camera);

  Duration? _noPadSince;
  bool _noPadSpoken = false;
  bool _resendDue = false;

  bool _running = false;
  GuidanceMode _mode = GuidanceMode.offline;
  bool _modeKnown = false;
  List<Hazard> _hazards = const [];
  HapticCommand _haptics = HapticCommand.silent;
  HapticCommand _lastSent = HapticCommand.silent;
  Duration _lastSentAt = Duration.zero;
  int _hapticSeq = 0;
  int _sendGeneration = 0;
  Duration? _dangerSince;
  TofAnalysis _analysis = TofAnalysis.empty;
  Duration? _analysisAt;
  List<Detection> _detections = const [];
  Uint8List? _lastJpeg;
  final _events = <CaneEvent>[];
  final _lowBatterySpoken = <UnitLink>{};
  final _held = <int, (Severity, Duration)>{};
  int _groundFrames = 0;

  EmergencyState _emergency = const NoEmergency();
  Duration? _emergencyStartedAt;
  Duration? _lastHelpCallAt;

  int _emergencyRun = 0;

  CaneSettings get settings => _settings;
  bool get running => _running;
  GuidanceMode get mode => _mode;

  List<Hazard> get hazards => _hazards;

  Hazard? get primary =>
      _hazards.isEmpty || _hazards.first.severity < Severity.caution
      ? null
      : _hazards.first;

  HapticCommand get haptics => _haptics;
  TofAnalysis get tofAnalysis => _analysis;
  TofFrame? get tofFrame => _tof;

  ImuSample? get lastImu => _imu;

  int? lastInferenceMs;
  String? lastInferenceError;

  List<Detection> get detections => _detections;

  double? estimateDistanceM(Detection d) => _projector.estimateDistanceM(d);
  Uint8List? get lastJpeg => _lastJpeg;
  List<CaneEvent> get events => List.unmodifiable(_events);
  EmergencyState get emergency => _emergency;

  bool get sensorAlive => _alive(sensor, _tofAt, _sensorDeadAfter);

  /// Ground evidence expires before the sensor link does. Guide can only show clear while that evidence is fresh.
  bool get tofFresh {
    final at = _analysisAt;
    return sensorAlive && at != null && _clock() - at < _tofStaleAfter;
  }

  bool get cameraAlive => _alive(camera, _frameAt, _cameraDeadAfter);

  bool get visionOk => vision == VisionState.working;

  bool get visionFault =>
      vision == VisionState.slow || vision == VisionState.failed;

  VisionState get vision {
    if (!cameraAlive) return VisionState.unavailable;
    if (_visionFailed) return VisionState.failed;
    final now = _clock();
    final usable = _usableAt;
    if (usable != null && now - usable < _visionStaleAfter) {
      return VisionState.working;
    }
    if (!_running && detector != null) return VisionState.starting;
    final from = _visionGraceFrom;
    if (from != null &&
        now - from < _inferenceDeadline &&
        (usable == null || usable < from)) {
      return VisionState.starting;
    }
    return VisionState.slow;
  }

  bool get padReachable => _routes().any((route) => !route.failed);

  PadRouteState get padRoute {
    final route = _cameraRoute;
    if (!route.connected) return PadRouteState.unreachable;
    if (route.faulted) return PadRouteState.faulted;
    if (route.failed) return PadRouteState.failed;
    return route.confirmed ? PadRouteState.confirmed : PadRouteState.untested;
  }

  Hazard? hazardIn(Zone zone) {
    for (final h in _hazards) {
      if (h.zone == zone && h.severity >= Severity.caution) return h;
    }
    return null;
  }

  bool _alive(UnitLink link, Duration? lastData, Duration limit) =>
      link.state.value == LinkState.connected &&
      lastData != null &&
      _clock() - lastData < limit;

  void updateSettings(CaneSettings next) {
    if (next.language != _settings.language) {
      _speech.stop();
      _speech.setLanguage(next.language);
      _announcer.reset();
    }
    if (next.sweepCalibration != _settings.sweepCalibration) {
      _motion.calibration = next.sweepCalibration;
    }
    _settings = next;
    _speech.setRate(next.speechRate);
    if (!next.speechEnabled) _speech.stop();
    notifyListeners();
  }

  void start() {
    if (_running) return;
    _running = true;
    _announcer.reset();
    _tracker.clear();
    _fall.reset();
    if (_visionGraceFrom != null) _visionGraceFrom = _clock();
    final starting = vision == VisionState.starting;
    _log(EventType.system, Severity.info, (copy) => copy.guidanceStarted);
    _say(switch (_mode) {
      GuidanceMode.full => copy.guidanceOn,
      GuidanceMode.sensorOnly =>
        starting
            ? copy.guidanceOnStarting
            : visionFault
            ? copy.guidanceOnVisionFailed
            : copy.guidanceOnNoCamera,
      GuidanceMode.cameraOnly => copy.guidanceOnNoSensor,
      GuidanceMode.offline =>
        starting
            ? copy.guidanceOnStartingNoSensor
            : visionFault
            ? copy.guidanceOnFailedNoSensor
            : copy.guidanceOnOffline,
    }, interrupt: true);
    notifyListeners();
  }

  void pause() {
    if (!_running) return;
    _running = false;
    _hazards = const [];
    _dangerSince = null;
    _tracker.clear();
    _endLookAhead();
    _log(EventType.system, Severity.info, (copy) => copy.guidancePaused);
    _say(copy.guidancePausedSpoken, interrupt: true);
    _sendHaptics(HapticCommand.silent, _clock());
    notifyListeners();
  }

  String describeScene() {
    final parts = <String>[];
    if (!_running) {
      parts.add(copy.pausedSpoken);
    } else {
      final notable = _hazards.take(4).toList();
      if (notable.isEmpty) {
        parts.add(switch (_mode) {
          GuidanceMode.offline =>
            visionFault
                ? copy.visionFailedNoSensor
                : copy.caneNotConnectedSpoken,
          GuidanceMode.cameraOnly => copy.sceneCameraOnly,
          _ =>
            tofFresh && _analysis.pathGroundSeen
                ? copy.sceneClear
                : copy.sceneNothingNear,
        });
      } else {
        for (final h in notable) {
          parts.add(Phrases.sceneHazard(h, _settings));
        }
      }
    }
    switch (_mode) {
      case GuidanceMode.full:
        break;
      case GuidanceMode.sensorOnly:
        parts.add(
          visionFault ? copy.visionNotWorking : copy.cameraNotConnected,
        );
      case GuidanceMode.cameraOnly:
        parts.add(copy.sensorNotConnected);
      case GuidanceMode.offline:
        if (_running) break;
        parts.add(
          visionFault ? copy.visionFailedNoSensor : copy.caneNotConnectedSpoken,
        );
    }
    final text = parts.join(' ');
    _speech.speak(text, interrupt: true);
    return text;
  }

  Future<bool> testPad(Set<Zone> zones) async {
    final command = HapticCommand(
      left: zones.contains(Zone.left) ? 255 : 0,
      center: zones.contains(Zone.center) ? 255 : 0,
      right: zones.contains(Zone.right) ? 255 : 0,
      pattern: HapticPattern.tick,
      ttl: const Duration(milliseconds: 400),
    ).withSeq(_hapticSeq++);
    ++_sendGeneration;
    for (final route in _routes()) {
      final answer = Completer<bool>();
      route.waiters[command.seq] = answer;
      route.register(command.seq, _clock() + _padTestDeadline);
      final sent = await _handOver(route, command);
      // The simulator can acknowledge the command before the write completes.
      final taken =
          sent &&
          (answer.isCompleted
              ? await answer.future
              : await answer.future.timeout(
                  _padTestDeadline,
                  onTimeout: () => false,
                ));
      route.waiters.remove(command.seq);
      if (_disposed) return taken;
      if (taken) {
        _phoneHaptics.stop();
        return true;
      }
      _failRoute(route, _clock());
    }
    if (_settings.phoneVibration) _phoneHaptics.play(command);
    return false;
  }

  void triggerEmergency(EmergencyReason reason) {
    if (_emergency is! NoEmergency) return;
    final total = reason == EmergencyReason.manual
        ? 5
        : _settings.emergencyCountdownS;
    _emergencyRun++;
    _emergencyStartedAt = _clock();
    _emergency = EmergencyCountdown(reason, total, total);
    final who = _settings.emergencyContactName.trim().isEmpty
        ? copy.forHelp
        : _settings.emergencyContactName.trim();
    final lead = reason == EmergencyReason.possibleFall
        ? copy.fallQuestionSpoken
        : '';
    _log(
      EventType.emergency,
      Severity.danger,
      (copy) => reason == EmergencyReason.possibleFall
          ? copy.possibleFall
          : copy.helpRequested,
      detail: (copy) => copy.countdownStarted(total),
    );
    _say(
      copy.emergencyCountdownSpoken(lead, who, total),
      interrupt: true,
      always: true,
    );
    notifyListeners();
  }

  void cancelEmergency({String? spoken}) {
    if (_emergency is NoEmergency) return;
    _emergencyRun++;
    _emergency = const NoEmergency();
    _emergencyStartedAt = null;
    _lastHelpCallAt = null;
    _fall.reset();
    _log(EventType.emergency, Severity.info, (copy) => copy.emergencyCancelled);
    _say(spoken ?? copy.cancelled, interrupt: true, always: true);
    _sendHaptics(HapticCommand.silent, _clock());
    notifyListeners();
  }

  void _onSensorLink() {
    if (sensor.state.value == LinkState.connected) return;
    // A reconnect invalidates the old measurements and sequence baseline because the board may have restarted.
    _tofSeq.reset();
    _imuSeq.reset();
    _tof = null;
    _tofAt = null;
    _tofDirty = false;
    _imu = null;
    _imuAt = null;
    _imuHistory.clear();
    _motion.reset();
    _lastStroke = null;
    _updateMotion(_clock());
    _lastMagCalibrated = null;
    _sweep.reset();
    _fall.reset();
    _analysis = TofAnalysis.empty;
    _analysisAt = null;
    _groundFrames = 0;
    _tracker.forget((t) => !t.distanceIsEstimate || _tofOnly(t.kind));
  }

  void _onCameraLink() {
    if (camera.state.value == LinkState.connected) return;
    if (_detecting) _resetDetector();
    _cameraRoute.reset();
    _resendDue = true;
    _frameSeq.reset();
    _frameAt = null;
    _lastJpeg = null;
    _detections = const [];
    _visionGraceFrom = null;
    _usableAt = null;
    _visionFailed = false;
    _detectFailures = 0;
    _tracker.forget((t) => t.distanceIsEstimate);
    _detectRun++;
    _detecting = false;
    _pendingDetections = null;
  }

  static bool _tofOnly(HazardKind kind) =>
      kind == HazardKind.dropOff || kind == HazardKind.overhead;

  void _onTof(TofFrame frame) {
    if (frame.ageMs >= 255) return;
    final now = _clock();
    if (!_tofSeq.accept(frame.seq, now, resyncAfter: _sensorDeadAfter)) {
      return;
    }
    _tof = frame;
    _tofAt = now - Duration(milliseconds: frame.ageMs);
    _tofDirty = true;
  }

  void _onImu(ImuSample sample) {
    final now = _clock();
    final previous = _imuSeq.last;
    if (!_imuSeq.accept(sample.seq, now, resyncAfter: _sensorDeadAfter)) {
      return;
    }
    final contiguous =
        previous != null && ((sample.seq - previous) & 0xff) == 1;
    _imu = sample;
    _imuAt = now;
    _imuCount++;
    _tell((p) => p.imu(this, sample, now));
    final stroke = _motion.add(sample, now);
    if (stroke != null) _onStroke(stroke, now);
    _updateMotion(now);
    // Switching between gyro and compass changes the heading reference used by the sweep tracker.
    if (_lastMagCalibrated != null &&
        sample.magCalibrated != _lastMagCalibrated) {
      _sweep.reset();
    }
    _lastMagCalibrated = sample.magCalibrated;
    _sweep.update(sample.headingDeg, now);
    _imuHistory.add((now, sample, _sweep.offsetDeg));
    while (_imuHistory.length > 1 &&
        now - _imuHistory.first.$1 > const Duration(seconds: 1)) {
      _imuHistory.removeAt(0);
    }
    if (!_running || !_settings.fallDetection) return;
    switch (_fall.add(sample, now, contiguous: contiguous)) {
      case FallSignal.possibleFall:
        triggerEmergency(EmergencyReason.possibleFall);
      case FallSignal.recovered:
        final e = _emergency;
        if (e is EmergencyCountdown &&
            e.reason == EmergencyReason.possibleFall) {
          cancelEmergency(spoken: copy.pickedUpCancelled);
        }
      case null:
        break;
    }
  }

  void _updateMotion(Duration now) {
    final from = _motionWas;
    final to = _motion.currentAt(now).state;
    if (to == from) return;
    _motionWas = to;
    _tell((p) => p.motionChanged(this, from, to, now));
    if (to == MotionState.wideSweeping) _startLookAhead(now);
  }

  bool _probeFailed = false;

  void _tell(void Function(GuidanceProbe probe) report) {
    final probe = this.probe;
    if (probe == null) return;
    try {
      report(probe);
    } catch (e) {
      if (!_probeFailed) debugPrint('Guidance probe: $e');
      _probeFailed = true;
    }
  }

  void _onFrame(CameraFrame frame) {
    final now = _clock();
    if (!_frameSeq.accept(frame.seq, now, resyncAfter: _cameraDeadAfter)) {
      return;
    }
    _visionGraceFrom ??= now;
    final at = now - Duration(milliseconds: frame.ageMs);
    _frameAt = at;
    if (frame.jpeg != null) _lastJpeg = frame.jpeg;
    final sweepThen = _sweepAt(at);
    final annotations = frame.annotations;
    if (annotations != null) {
      _detectFailures = 0;
      _visionFailed = false;
      _pendingDetections = (annotations, at, sweepThen, _recognised(at, now));
      return;
    }
    final jpeg = frame.jpeg;
    if (jpeg == null) return;
    final detector = this.detector;
    if (detector == null) {
      _visionFailed = true;
      return;
    }
    if (_detecting ||
        _detectorResetting ||
        _detectorResetFailedAt != null ||
        !_running) {
      return;
    }
    _detecting = true;
    _detectStartedAt = now;
    final run = ++_detectRun;
    final watch = Stopwatch()..start();
    Future.sync(() => detector.detect(jpeg, crop: activeStreamCrop))
        .then(
          (d) {
            if (_disposed || run != _detectRun) return;
            lastInferenceMs = watch.elapsedMilliseconds;
            lastInferenceError = null;
            _detectFailures = 0;
            _visionFailed = false;
            _pendingDetections = (d, at, sweepThen, _recognised(at, _clock()));
          },
          onError: (Object error) {
            if (_disposed || run != _detectRun) return;
            lastInferenceMs = watch.elapsedMilliseconds;
            lastInferenceError = error.toString();
            if (++_detectFailures >= _inferenceFailuresAllowed) {
              _visionFailed = true;
              _resetDetector();
            }
          },
        )
        .whenComplete(() {
          if (run == _detectRun) _detecting = false;
        });
  }

  bool _recognised(Duration at, Duration done) {
    if (done - at >= _cameraStaleAfter) return false;
    final last = _usableAt;
    if (last == null || at > last) _usableAt = at;
    return true;
  }

  void _watchInference(Duration now) {
    final failedAt = _detectorResetFailedAt;
    if (failedAt != null && now - failedAt >= _inferenceDeadline) {
      _resetDetector();
      return;
    }
    final started = _detectStartedAt;
    if (!_detecting || started == null) return;
    if (now - started < _inferenceDeadline) return;
    _detectRun++;
    _detecting = false;
    _detectFailures = _inferenceFailuresAllowed;
    _visionFailed = true;
    _resetDetector();
  }

  void _resetDetector() {
    final detector = this.detector;
    if (detector == null || _detectorResetting) return;
    _detectorResetting = true;
    _detectorResetFailedAt = null;
    Future.sync(detector.reset).then(
      (_) {
        if (_disposed) return;
        _detectorResetting = false;
      },
      onError: (Object _) {
        if (_disposed) return;
        _detectorResetting = false;
        _detectorResetFailedAt = _clock();
      },
    );
  }

  (ImuSample, double)? _orientationAt(Duration at) {
    (Duration, ImuSample, double)? best;
    for (final entry in _imuHistory) {
      if (best == null || (entry.$1 - at).abs() < (best.$1 - at).abs()) {
        best = entry;
      }
    }
    if (best == null || (best.$1 - at).abs() > _imuMatchWithin) return null;
    return (best.$2, best.$3);
  }

  double _sweepAt(Duration at) => _orientationAt(at)?.$2 ?? 0;

  bool requestLookAhead() {
    final accepted = _startLookAhead(_clock());
    if (!accepted) {
      _say(copy.lookAheadUnavailable, interrupt: false);
    } else if (!cameraOrientationKnown) {
      _say(copy.lookAheadManualNote, interrupt: false);
    }
    return accepted;
  }

  bool _startLookAhead(Duration now) {
    if (!_running ||
        !_settings.lookAhead ||
        !_settings.speechEnabled ||
        _settings.verbosity == Verbosity.minimal ||
        calibrating ||
        _emergency is! NoEmergency ||
        _lookAheadAt != null) {
      return false;
    }
    final last = _lastLookAhead;
    if (last != null && now - last < _lookAheadEvery) return false;
    _lookAheadAt = now;
    _lastLookAhead = now;
    _farSightings = null;
    _pendingDetail = null;
    _detailDone = false;
    _detailChecked = false;
    _tell((p) => p.lookAheadStarted(now));
    _lookAheadSpeechUntil = now + _lookAheadDeadline + _speakingTime('');
    _say(copy.lookingAhead, interrupt: true);
    if (!cameraAlive || !visionOk) {
      _detailDone = true;
      return true;
    }
    final id = _detailId = (_detailId + 1) & 0xff;
    _awaitingDetail = id;
    Future.sync(() => camera.requestDetail(id)).then(
      (sent) {
        if (!sent && !_disposed && _awaitingDetail == id) {
          _awaitingDetail = null;
          _detailDone = true;
        }
      },
      onError: (Object _) {
        if (!_disposed && _awaitingDetail == id) {
          _awaitingDetail = null;
          _detailDone = true;
        }
      },
    );
    return true;
  }

  void _onDetail(DetailFrame frame) {
    if (frame.id != _awaitingDetail) return;
    _awaitingDetail = null;
    if (frame.refused) {
      _detailDone = true;
      return;
    }
    _pendingDetail = (frame, _clock());
  }

  void _lookAheadTick(Duration now) {
    final started = _lookAheadAt;
    if (started == null) return;
    final pending = _pendingDetail;
    if (pending != null) _examineDetail(pending, now);
    if (!_detailDone && now - started < _lookAheadDeadline) return;
    final far = _farSightings ?? const <Observation>[];
    final detailChecked = _detailChecked;
    final cameraWorking = visionOk || detailChecked;
    final text = composeLookAhead(
      tracked: _hazards,
      far: far,
      cameraWorking: cameraWorking,
      detailChecked: detailChecked,
      ground: tofFresh && _analysis.pathGroundSeen
          ? NearGround.level
          : NearGround.unchecked,
      caveat: !_caveatSaid,
      settings: _settings,
    );
    if (cameraWorking) _caveatSaid = true;
    _endLookAhead();
    _lastLookAheadText = text;
    _tell((p) => p.lookAheadFinished(text, now, checked: detailChecked));
    _log(
      EventType.system,
      Severity.info,
      (copy) =>
          detailChecked ? copy.lookAheadEvent : copy.lookAheadUnavailableEvent,
      detail: (_) => text,
    );
    _lookAheadSpeechUntil = now + _speakingTime(text);
    _say(text, interrupt: false);
  }

  void _examineDetail((DetailFrame, Duration) pending, Duration now) {
    final (frame, receivedAt) = pending;
    final sweep = _sweepAt(receivedAt - Duration(milliseconds: frame.ageMs));
    final annotations = frame.annotations;
    if (annotations != null) {
      _pendingDetail = null;
      _farSightings = _projectDetail(annotations, sweep);
      _detailChecked = true;
      _detailDone = true;
      return;
    }
    final detector = this.detector;
    final jpeg = frame.jpeg;
    if (detector == null || jpeg == null) {
      _pendingDetail = null;
      _detailDone = true;
      return;
    }
    if (_detecting || _detectorResetting || _detectorResetFailedAt != null) {
      return;
    }
    _pendingDetail = null;
    _detecting = true;
    _detectStartedAt = now;
    final run = ++_detectRun;
    final look = _lookAheadAt;
    Future.sync(() => detector.detect(jpeg))
        .then(
          (d) {
            if (_disposed || run != _detectRun || look != _lookAheadAt) return;
            _farSightings = _projectDetail(d, sweep);
            _detailChecked = true;
            _detailDone = true;
          },
          onError: (Object _) {
            if (_disposed || run != _detectRun || look != _lookAheadAt) return;
            _detailDone = true;
          },
        )
        .whenComplete(() {
          if (run == _detectRun) _detecting = false;
        });
  }

  List<Observation> _projectDetail(
    List<Detection> detections,
    double sweepDeg,
  ) => [
    for (final s in _projector.project(detections, sweepDeg: sweepDeg))
      s.observation,
  ];

  Duration _speakingTime(String text) => Duration(
    milliseconds: (2000 + text.length * 80 / (_settings.speechRate / 0.55))
        .clamp(2000, 20000)
        .round(),
  );

  void _probeOnSweep(Duration now) {
    final live = {for (final h in _hazards) h.id};
    _lookedAheadFor.removeWhere((id) => !live.contains(id));
    final state = motion.state;
    if (state != MotionState.sweeping && state != MotionState.wideSweeping) {
      return;
    }
    for (final h in _hazards) {
      if (h.severity < Severity.warning) break;
      if (_lookedAheadFor.contains(h.id) || now - h.firstSeen < _probeAfter) {
        continue;
      }
      if (_startLookAhead(now)) _lookedAheadFor.add(h.id);
      return;
    }
  }

  void _endLookAhead() {
    _lookAheadAt = null;
    _awaitingDetail = null;
    _pendingDetail = null;
    _farSightings = null;
    _detailDone = false;
    _detailChecked = false;
  }

  bool startSweepCalibration() {
    if (!sensorAlive) return false;
    final calibrator = _calibrator = SweepCalibrator();
    final now = _calibrationStepAt = _clock();
    _tell((p) => p.calibration(calibrator, now));
    _say(copy.calibrationUsualSpoken, interrupt: true, always: true);
    notifyListeners();
    return true;
  }

  void cancelSweepCalibration() {
    if (!calibrating) return;
    _calibrator = null;
    _calibrationStepAt = null;
    _tell((p) => p.calibration(null, _clock()));
    _say(copy.calibrationCancelledSpoken, interrupt: true, always: true);
    notifyListeners();
  }

  void _onStroke(SweepStroke stroke, Duration now) {
    _lastStroke = stroke;
    _tell((p) => p.stroke(stroke, now));
    final c = _calibrator;
    if (c == null) return;
    final before = c.remaining;
    if (c.add(stroke)) {
      _calibrationMoved(c, now);
    } else if (c.remaining != before) {
      _tell((p) => p.calibration(c, now));
    }
  }

  void _watchCalibration(Duration now) {
    final c = _calibrator;
    final at = _calibrationStepAt;
    if (c == null || at == null || !calibrating) return;
    if (now - at < _calibrationStepLimit) return;
    c.timeOut();
    _calibrationMoved(c, now);
  }

  void _calibrationMoved(SweepCalibrator c, Duration now) {
    _calibrationStepAt = now;
    _tell((p) => p.calibration(c, now));
    switch (c.step) {
      case CalibrationStep.usual:
        break;
      case CalibrationStep.wide:
        _say(copy.calibrationWideSpoken, interrupt: true, always: true);
      case CalibrationStep.done:
        final result = c.result!;
        _say(
          copy.calibrationDoneSpoken(
            result.usualDeg.round(),
            result.wideDeg.round(),
          ),
          interrupt: true,
          always: true,
        );
        onSweepCalibrated?.call(result);
      case CalibrationStep.failed:
        _say(
          switch (c.problem) {
            CalibrationProblem.notWider => copy.calibrationNotWiderSpoken,
            _ => copy.calibrationTooFewSpoken,
          },
          interrupt: true,
          always: true,
        );
    }
    notifyListeners();
  }

  void step() {
    final now = _clock();
    _updateMotion(now);
    _watchInference(now);
    _updateMode(now);
    _tickEmergency(now);
    _watchCalibration(now);
    if (_running) {
      _perceive(now);
      _decide(now);
      _probeOnSweep(now);
      _lookAheadTick(now);
      _narrate(now);
    }
    _actuate(now);
    _watchHealth(now);
    _tell((p) => p.stepped(this, now));
    notifyListeners();
  }

  void _updateMode(Duration now) {
    final next = switch ((sensorAlive, visionOk)) {
      (true, true) => GuidanceMode.full,
      (true, false) => GuidanceMode.sensorOnly,
      (false, true) => GuidanceMode.cameraOnly,
      (false, false) => GuidanceMode.offline,
    };
    final visionFault = this.visionFault;
    final lossWasVision = _cameraLossWasVision;
    if (!visionOk) _cameraLossWasVision = visionFault;
    final vision = this.vision;
    final newFault =
        visionFault &&
        _visionWas != VisionState.slow &&
        _visionWas != VisionState.failed;
    final ready =
        vision == VisionState.working && _visionWas == VisionState.starting;
    _visionWas = vision;
    if (next == _mode && _modeKnown && !newFault) return;
    final previous = _mode;
    final first = !_modeKnown;
    _mode = next;
    _modeKnown = true;
    if (!sensorAlive) {
      _analysis = TofAnalysis.empty;
      _analysisAt = null;
      _groundFrames = 0;
      _tracker.forget((t) => !t.distanceIsEstimate || _tofOnly(t.kind));
    }
    if (!visionOk) _detections = const [];
    if (first) return;

    (String, String, Severity) messages(AppLocalizations copy) {
      final back = lossWasVision ? copy.recognitionBack : copy.cameraBack;
      return switch (next) {
        GuidanceMode.full => (
          copy.bothConnected,
          previous == GuidanceMode.sensorOnly
              ? ready
                    ? copy.recognitionReady
                    : back
              : previous == GuidanceMode.cameraOnly
              ? copy.sensorBack
              : copy.caneConnectedSpoken,
          Severity.info,
        ),
        GuidanceMode.sensorOnly => (
          previous == GuidanceMode.offline
              ? copy.sensorConnected
              : visionFault
              ? copy.recognitionStopped
              : copy.cameraLost,
          previous == GuidanceMode.offline
              ? visionFault
                    ? copy.sensorConnectedVisionFailed
                    : copy.sensorConnectedCameraOffline
              : visionFault
              ? copy.recognitionStoppedSensorWorks
              : copy.cameraLostSensorWorks,
          previous == GuidanceMode.offline ? Severity.info : Severity.warning,
        ),
        GuidanceMode.cameraOnly => (
          previous == GuidanceMode.offline
              ? copy.cameraConnected
              : copy.sensorLost,
          previous == GuidanceMode.offline
              ? ready
                    ? copy.recognitionReadySensorOffline
                    : copy.cameraConnectedSensorOffline
              : copy.sensorLostCameraOnly,
          previous == GuidanceMode.offline ? Severity.info : Severity.warning,
        ),
        GuidanceMode.offline =>
          visionFault
              ? (
                  copy.recognitionStopped,
                  copy.recognitionStoppedNoWarnings,
                  Severity.danger,
                )
              : (
                  copy.caneDisconnectedEvent,
                  copy.caneDisconnectedNoWarnings,
                  Severity.danger,
                ),
      };
    }

    final (_, spoken, severity) = messages(copy);
    _log(EventType.system, severity, (copy) => messages(copy).$1);
    if (_running) _say(spoken, interrupt: severity >= Severity.warning);
  }

  void _perceive(Duration now) {
    List<Observation>? tofNow;
    final tof = _tof;
    final tofAt = _tofAt;
    if (_tofDirty && tof != null && tofAt != null && sensorAlive) {
      _tofDirty = false;
      final orientation = _orientationAt(tofAt);
      final imu = orientation?.$1;
      _analysis = imu == null
          ? TofAnalysis.empty
          : _analyzer.analyze(
              tof,
              pitchDeg: imu.pitchDeg,
              rollDeg: imu.rollDeg,
              sweepDeg: orientation?.$2 ?? 0,
              dropOffKnown: _tracker.tracksDropOff,
            );
      _analysisAt = _tofAt;
      tofNow = _analysis.observations;
      final atEdge = tofNow.any((o) => o.kind == HazardKind.dropOff);
      _groundFrames = _analysis.pathGroundSeen && !atEdge
          ? _groundFrames + 1
          : 0;
      if (_groundFrames == 5) _tracker.clearDropOffs();
    }

    List<CameraSighting>? cameraNow;
    final pending = _pendingDetections;
    if (pending != null) {
      _pendingDetections = null;
      final (detections, _, sweepThen, timely) = pending;
      _detections = detections;
      if (timely) {
        cameraNow = _projector.project(detections, sweepDeg: sweepThen);
      }
    }

    if (cameraNow != null) {
      final at = _analysisAt;
      final tofFresh = at != null && now - at < _tofStaleAfter;
      _tracker.update(
        now,
        fuse(tofFresh ? _analysis.observations : const [], cameraNow),
      );
    } else if (tofNow != null) {
      _tracker.update(now, tofNow);
    } else {
      _tracker.prune(now);
    }
  }

  void _decide(Duration now) {
    final hazards = <Hazard>[];
    for (final t in _tracker.confirmed()) {
      var kind = t.kind;
      var label = t.label;
      if (_settings.mutedKinds.contains(kind)) {
        if (t.distanceIsEstimate) continue;
        kind = HazardKind.obstacle;
        label = copyFor(AppLanguage.en).obstacleNoun;
      }
      hazards.add(
        Hazard(
          id: t.id,
          kind: kind,
          zone: t.zone,
          bearingDeg: t.bearingDeg,
          distanceM: t.distanceM,
          closingSpeedMps: t.closingSpeedMps,
          severity: _hold(t.id, _policy.assess(t, _settings, now), now),
          source: t.source,
          label: label,
          distanceIsEstimate: t.distanceIsEstimate,
          firstSeen: t.firstSeen,
        ),
      );
    }
    hazards.sort((a, b) {
      final bySeverity = b.severity.index.compareTo(a.severity.index);
      return bySeverity != 0 ? bySeverity : a.distanceM.compareTo(b.distanceM);
    });
    final live = {for (final h in hazards) h.id};
    _held.removeWhere((id, _) => !live.contains(id));
    _hazards = hazards;
    if (hazards.isNotEmpty && hazards.first.severity == Severity.danger) {
      _dangerSince ??= now;
    } else {
      _dangerSince = null;
    }
  }

  Severity _hold(int id, Severity raw, Duration now) {
    final held = _held[id];
    if (held == null ||
        raw >= held.$1 ||
        now - held.$2 >= const Duration(milliseconds: 600)) {
      _held[id] = (raw, now);
      return raw;
    }
    return held.$1;
  }

  void _narrate(Duration now) {
    // Keep announcements pending during an emergency so they can be spoken after cancellation.
    if (_emergency is! NoEmergency) return;
    final quiet = _lookAheadSpeechUntil;
    final h = _announcer.pick(
      _hazards,
      _settings,
      now,
      holdRepeats: quiet != null && now < quiet,
    );
    if (h == null) return;
    final unit = _settings.unit;
    String distance(AppLocalizations copy) =>
        Phrases.distanceCompact(h.distanceM, unit);
    _log(
      EventType.hazard,
      h.severity,
      (copy) => Phrases.headline(h, AppLanguage.values.byName(copy.localeName)),
      detail: (copy) => h.distanceIsEstimate
          ? copy.estimatedDistance(distance(copy))
          : distance(copy),
      zone: h.zone,
      kind: h.kind,
    );
    _say(
      Phrases.spoken(h, _settings),
      interrupt: h.severity == Severity.danger,
    );
  }

  void _actuate(Duration now) {
    final HapticCommand command;
    if (_emergency is! NoEmergency) {
      command = const HapticCommand(
        left: 255,
        center: 255,
        right: 255,
        pattern: HapticPattern.sos,
      );
    } else if (_running) {
      final since = _dangerSince;
      command = _composer.compose(
        _hazards,
        _settings.hapticStrength,
        dangerFor: since == null ? null : now - since,
        cameraRingM: _settings.cameraRingM,
        tofRingM: _settings.tofRingM,
      );
    } else {
      command = HapticCommand.silent;
    }
    _haptics = command;

    for (final route in [_cameraRoute]) {
      final since = route.awaitingSince;
      if (since != null && now - since >= _ackDeadline) _failRoute(route, now);
      final faulted = route.connected && route.faulted;
      if (faulted != route.wasFaulted) {
        route.wasFaulted = faulted;
        route.settle();
        _resendDue = true;
        if (faulted) {
          _log(
            EventType.system,
            Severity.warning,
            (copy) => copy.padDriverFault(
              Phrases.unitName(
                route.link.displayName,
                AppLanguage.values.byName(copy.localeName),
              ),
            ),
            detail: (copy) => copy.noPad,
          );
        } else if (route.connected) {
          route.faultSpoken = false;
          _log(
            EventType.system,
            Severity.info,
            (copy) => copy.padDriverRecovered(
              Phrases.unitName(
                route.link.displayName,
                AppLanguage.values.byName(copy.localeName),
              ),
            ),
          );
        }
      }
    }

    final changed = !command.sameOutput(_lastSent);
    final renew = !command.isSilent && now - _lastSentAt >= _resendEvery;
    if (changed || renew || _resendDue) _sendHaptics(command, now);
  }

  List<_PadRoute> _routes() => [
    if (_cameraRoute.connected && !_cameraRoute.faulted) _cameraRoute,
  ];

  Future<bool> _handOver(_PadRoute route, HapticCommand command) async {
    try {
      return await route.link.sendHaptics(command);
    } catch (_) {
      return false;
    }
  }

  Future<bool> _sendHaptics(HapticCommand command, Duration now) async {
    final stamped = command.withSeq(_hapticSeq++);
    _lastSent = command;
    _lastSentAt = now;
    _resendDue = false;
    final generation = ++_sendGeneration;
    final routes = _routes();

    for (final route in routes) {
      if (!route.failed) continue;
      route.register(stamped.seq, now + _ackDeadline);
      unawaited(_handOver(route, stamped));
    }
    for (final route in routes) {
      if (route.failed) continue;
      route.register(stamped.seq, now + _ackDeadline);
      route.expect(stamped.seq, now);
      final sent = await _handOver(route, stamped);
      if (generation != _sendGeneration || _disposed) return sent;
      if (sent) {
        _phoneHaptics.stop();
        return true;
      }
      _failRoute(route, now, resend: false);
    }

    if (_settings.phoneVibration) {
      if (command.isSilent) {
        _phoneHaptics.stop();
      } else {
        _phoneHaptics.play(stamped);
      }
    }
    return false;
  }

  void _onAck(_PadRoute route, HapticAck ack) {
    if (_disposed || !route.connected) return;
    if (!route.claim(ack.seq, _clock())) return;
    final waiter = route.waiters.remove(ack.seq);
    if (waiter != null && !waiter.isCompleted) waiter.complete(ack.accepted);
    if (!ack.accepted) {
      _failRoute(route, _clock());
      return;
    }
    final awaiting = route.awaitingSeq;
    if (awaiting != null && ((ack.seq - awaiting) & 0xff) < 0x80) {
      route.settle();
    }
    route.confirmed = true;
    if (!route.failed) return;
    final spoken = route.failureSpoken;
    route.failedAt = null;
    route.failureSpoken = false;
    _log(
      EventType.system,
      Severity.info,
      (copy) => copy.padResponding(
        Phrases.unitName(
          route.link.displayName,
          AppLanguage.values.byName(copy.localeName),
        ),
      ),
    );
    if (spoken && _running) {
      _say(
        copy.padBack(
          Phrases.unitName(route.link.displayName, _settings.language),
        ),
        interrupt: false,
      );
    }
  }

  void _failRoute(_PadRoute route, Duration now, {bool resend = true}) {
    route.settle();
    if (route.failed) return;
    route.failedAt = now;
    route.confirmed = false;
    if (resend) _resendDue = true;
    _log(
      EventType.system,
      Severity.warning,
      (copy) => copy.padNotResponding(
        Phrases.unitName(
          route.link.displayName,
          AppLanguage.values.byName(copy.localeName),
        ),
      ),
      detail: (copy) => copy.noPad,
    );
  }

  void _tickEmergency(Duration now) {
    final e = _emergency;
    if (e is EmergencyCountdown) {
      final elapsed = (now - _emergencyStartedAt!).inSeconds;
      final remaining = e.totalS - elapsed;
      if (remaining <= 0) {
        _activateEmergency(e.reason, now);
      } else if (remaining != e.remainingS) {
        _emergency = EmergencyCountdown(e.reason, remaining, e.totalS);
        if (remaining <= 5 || remaining % 10 == 0) {
          _say('$remaining', interrupt: false, always: true);
        }
      }
    } else if (e is EmergencyActive) {
      final last = _lastHelpCallAt;
      if (last == null || now - last >= const Duration(seconds: 8)) {
        _lastHelpCallAt = now;
        if (last != null) _say(copy.helpNeeded, interrupt: false, always: true);
      }
    }
  }

  void _activateEmergency(EmergencyReason reason, Duration now) {
    final name = _settings.emergencyContactName.trim();
    final phone = _settings.emergencyContactPhone.trim();
    final run = _emergencyRun;
    _emergency = EmergencyActive(reason, contactName: name);
    _lastHelpCallAt = now;
    _log(EventType.emergency, Severity.danger, (copy) => copy.callingHelp);
    _say(
      phone.isEmpty
          ? copy.noContactHelp
          : copy.contactingNow(name.isEmpty ? copy.emergencyContact : name),
      interrupt: true,
      always: true,
    );
    _dispatcher
        .dispatch(
          name: name,
          phone: phone,
          language: _settings.language,
          reason: reason == EmergencyReason.possibleFall
              ? copy.fallReason
              : copy.manualReason,
          stillWanted: () => !_disposed && run == _emergencyRun,
        )
        .catchError((Object _) => DispatchResult.failed)
        .then((result) {
          if (_disposed || run != _emergencyRun) return;
          if (_emergency is! EmergencyActive) return;
          final ok = result == DispatchResult.sent;
          _emergency = EmergencyActive(
            reason,
            contacted: ok,
            contactName: name,
          );
          _log(
            EventType.emergency,
            ok ? Severity.info : Severity.danger,
            (copy) => switch (result) {
              DispatchResult.sent => copy.contactNotified,
              DispatchResult.noContact => copy.noContact,
              DispatchResult.failed => copy.contactFailed,
            },
          );
          notifyListeners();
        });
  }

  void _watchHealth(Duration now) {
    final route = _cameraRoute;
    if (route.wasFaulted && !route.faultSpoken) {
      route.faultSpoken = true;
      if (_running) {
        _say(
          _settings.phoneVibration
              ? copy.padMotorFaultPhone
              : copy.padMotorFault,
          interrupt: false,
        );
      }
    }
    final failedAt = route.failedAt;
    if (failedAt != null &&
        !route.failureSpoken &&
        route.connected &&
        now - failedAt >= _routeFailureSpokenAfter) {
      route.failureSpoken = true;
      if (_running) {
        _say(
          _settings.phoneVibration
              ? copy.padNoResponsePhone
              : copy.padNoResponse,
          interrupt: false,
        );
      }
    }
    _watchSensorOnlyPad(now);
    for (final link in <UnitLink>[sensor, camera]) {
      final status = link.status.value;
      if (status == null || link.state.value != LinkState.connected) continue;
      if (!status.batteryKnown ||
          status.batteryPercent > 20 ||
          status.charging) {
        _lowBatterySpoken.remove(link);
      } else if (status.batteryPercent <= 15 && _lowBatterySpoken.add(link)) {
        String text(AppLocalizations copy) => copy.unitBatteryLow(
          Phrases.unitName(
            link.displayName,
            AppLanguage.values.byName(copy.localeName),
          ),
          status.batteryPercent,
        );
        _log(EventType.system, Severity.warning, (copy) => text(copy));
        if (_running) _say(text(copy), interrupt: false);
      }
    }
  }

  void _watchSensorOnlyPad(Duration now) {
    final sensorOnly =
        sensor.state.value == LinkState.connected &&
        camera.state.value != LinkState.connected;
    if (!sensorOnly) {
      _noPadSince = null;
      _noPadSpoken = false;
      return;
    }
    final since = _noPadSince ??= now;
    if (_noPadSpoken || !_running || now - since < _routeFailureSpokenAfter) {
      return;
    }
    _noPadSpoken = true;
    _log(
      EventType.system,
      Severity.warning,
      (copy) => copy.noPadSensorOnlyEvent,
      detail: (copy) => _settings.phoneVibration
          ? copy.phoneVibratesInstead
          : copy.warningsSpokenOnly,
    );
    _say(
      _settings.phoneVibration
          ? copy.noPadSensorOnlyPhone
          : copy.noPadSensorOnly,
      interrupt: false,
    );
  }

  void _applyGeometry() {
    _analyzer = TofAnalyzer(geometry: geometry);
    _projector = CameraProjector(
      geometry: geometry,
      minScore: _settings.visionModel.minScore,
    );
    _tracker = HazardTracker(geometry: geometry);
  }

  void _say(String text, {required bool interrupt, bool always = false}) {
    if (!_settings.speechEnabled && !always) return;
    _speech.speak(text, interrupt: interrupt);
  }

  void _log(
    EventType type,
    Severity severity,
    String Function(AppLocalizations) title, {
    String Function(AppLocalizations)? detail,
    Zone? zone,
    HazardKind? kind,
  }) {
    final titles = {
      for (final language in AppLanguage.values)
        language: title(copyFor(language)),
    };
    final details = {
      for (final language in AppLanguage.values)
        language: detail?.call(copyFor(language)),
    };
    _events.insert(
      0,
      CaneEvent(
        at: _wallClock(),
        type: type,
        severity: severity,
        title: titles[AppLanguage.en]!,
        detail: details[AppLanguage.en],
        translateTitle: (language) => titles[language]!,
        translateDetail: (language) => details[language],
        zone: zone,
        kind: kind,
      ),
    );
    if (_events.length > _maxEvents) _events.removeLast();
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    sensor.state.removeListener(_onSensorLink);
    camera.state.removeListener(_onCameraLink);
    _cameraRoute.reset();
    for (final s in _subs) {
      s.cancel();
    }
    _speech.stop();
    _phoneHaptics.stop();
    super.dispose();
  }
}
