import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/guidance/engine.dart';
import 'package:naedim/core/guidance/look_ahead.dart';
import 'package:naedim/core/model/hazard.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/core/perception/detection.dart';
import 'package:naedim/core/perception/motion.dart';

import '../support/fakes.dart';
import '../support/harness.dart';
import '../support/walk.dart';

/// A distant person visible only outside the stream crop.
const _farPerson = Detection(
  label: 'person',
  score: 0.7,
  box: Rect.fromLTWH(0.49, 0.45, 0.02, 0.0737),
);

Rig _rig({CaneSettings settings = const CaneSettings(fallDetection: false)}) {
  final detector = ScriptedDetector();
  detector.next = () async =>
      detector.crops.last == null ? const [_farPerson] : const <Detection>[];
  return Rig(detector: detector, settings: settings)..engine.start();
}

void main() {
  group('composeLookAhead', () {
    Hazard hazard(String label, HazardKind kind, double d, double bearing) =>
        Hazard(
          id: 1,
          kind: kind,
          zone: Zone.center,
          bearingDeg: bearing,
          distanceM: d,
          closingSpeedMps: 0,
          severity: Severity.caution,
          source: HazardSource.camera,
          label: label,
          distanceIsEstimate: true,
          firstSeen: Duration.zero,
        );
    Observation far(String label, HazardKind kind, double d, double b) =>
        Observation(
          kind: kind,
          bearingDeg: b,
          distanceM: d,
          source: HazardSource.camera,
          label: label,
          distanceIsEstimate: true,
        );
    const s = CaneSettings();

    test('tracked first, far sightings added once, honest about limits', () {
      final text = composeLookAhead(
        tracked: [hazard('bench', HazardKind.seating, 3, 0)],
        far: [
          far('bench', HazardKind.seating, 3.6, 4),
          far('car', HazardKind.vehicle, 15, -30),
        ],
        cameraWorking: true,
        ground: NearGround.level,
        caveat: true,
        settings: s,
      );
      expect('bench'.allMatches(text.toLowerCase()).length, 1);
      expect(text, contains('Car on your left.'));
      expect(text, isNot(contains('meters')));
      expect(text, contains('Nearby ground looks level.'));
      expect(text, contains('curbs, steps or poles'));
    });

    test('nothing found is not called clear, a broken camera is said', () {
      final text = composeLookAhead(
        tracked: const [],
        far: const [],
        cameraWorking: false,
        ground: NearGround.unchecked,
        caveat: true,
        settings: s,
      );
      expect(text, isNot(contains('clear')));
      expect(text, contains('Nearby ground is not being checked.'));
      expect(text, contains('camera is not working'));
      expect(text, isNot(contains('curbs')));
      final nothing = composeLookAhead(
        tracked: const [],
        far: const [],
        cameraWorking: true,
        ground: NearGround.level,
        caveat: false,
        settings: s,
      );
      expect(nothing, contains('Nothing recognized further ahead.'));
    });

    test('Korean summary uses Korean copy', () {
      final text = composeLookAhead(
        tracked: const [],
        far: [far('person', HazardKind.person, 9, 0)],
        cameraWorking: true,
        ground: NearGround.level,
        caveat: true,
        settings: const CaneSettings(language: AppLanguage.ko),
      );
      expect(text, contains('연석'));
      expect(text, isNot(contains('person')));
    });
  });

  group('look-ahead', () {
    test('sweeping on at something detected starts one, said at once', () async {
      final rig = _rig();
      final walk = Walk(rig)..obstacle = true;
      // Keep the sweep width normal to exercise the stopped-at-hazard trigger.
      await walk.sweep(16, 40, 600);
      expect(rig.engine.motion.state, MotionState.sweeping);
      expect(rig.engine.primary?.severity, Severity.danger);
      expect(rig.camera.detailRequests, hasLength(1));
      final ack = rig.speech.said.lastWhere((s) => s.$2 == 'Looking ahead.');
      expect(rig.speech.interrupts, contains(ack.$1));

      await walk.sweep(16, 40, 600);
      expect(rig.camera.detailRequests, hasLength(1));
    });

    test('a repeated stop waits for the look-ahead to be said', () async {
      final rig = _rig();
      final walk = Walk(rig)..obstacle = true;
      await walk.sweep(8, 40, 600);
      final started = rig.speech.said
          .lastWhere((s) => s.$2 == 'Looking ahead.')
          .$1;
      await walk.sweep(50, 40, 600);
      final stops = [
        for (final (at, text) in rig.speech.said)
          if (at > started && text.startsWith('Stop')) at,
      ];
      expect(stops, isNotEmpty, reason: 'the stop comes round again');
      expect(stops.first - started, greaterThan(const Duration(seconds: 5)));
    });

    test(
      'a wide sweep asks for a detail picture and speaks what is far',
      () async {
        final rig = _rig();
        final walk = Walk(rig);
        await walk.sweep(16, 40, 600);
        expect(rig.engine.motion.state, MotionState.sweeping);
        expect(rig.camera.detailRequests, isEmpty);
        await walk.sweep(4, 90, 900);
        expect(rig.engine.motion.state, MotionState.wideSweeping);
        expect(rig.camera.detailRequests, hasLength(1));
        expect(rig.engine.lookingAhead, isTrue);
        expect(rig.speech.texts, contains('Looking ahead.'));

        rig.camera.detail.add(
          DetailFrame(
            id: rig.camera.detailRequests.single,
            jpeg: tinyJpeg,
            ageMs: 40,
            width: 800,
            height: 600,
          ),
        );
        // The stream is cropped. Detail capture uses the full frame.
        expect(rig.detector!.crops.toSet(), {GuidanceEngine.streamCrop});
        await walk.sweep(1, 90, 900);
        expect(rig.detector!.crops.where((c) => c == null), hasLength(1));
        expect(rig.engine.lookingAhead, isFalse);
        final summary = rig.engine.lastLookAhead!;
        expect(summary, contains('Person'));
        expect(summary, isNot(contains('meters')));
        expect(summary, contains('curbs, steps or poles'));
        expect(rig.speech.texts.last, summary);
        expect(rig.engine.hazards.where((h) => h.distanceM > 10), isEmpty);
      },
    );

    test('speaks with what it has when the camera refuses', () async {
      final rig = _rig();
      final walk = Walk(rig);
      await walk.sweep(16, 40, 600);
      await walk.sweep(4, 90, 900);
      final id = rig.camera.detailRequests.single;
      rig.camera.detail.add(DetailFrame(id: id));
      await walk.hold(const Duration(milliseconds: 100));
      expect(rig.engine.lookingAhead, isFalse);
      expect(
        rig.engine.lastLookAhead,
        contains('Nothing further ahead was checked.'),
      );
      expect(rig.engine.lastLookAhead, isNot(contains('Nothing recognized')));
    });

    test('gives up waiting after the deadline', () async {
      final rig = _rig();
      final walk = Walk(rig);
      await walk.sweep(16, 40, 600);
      await walk.sweep(4, 90, 900);
      expect(rig.engine.lookingAhead, isTrue);
      await walk.sweep(3, 90, 900);
      expect(rig.engine.lookingAhead, isFalse);
      expect(rig.engine.lastLookAhead, isNotNull);
    });

    test('not repeated within a few seconds, and off when asked', () async {
      final rig = _rig();
      final walk = Walk(rig);
      await walk.sweep(16, 40, 600);
      await walk.sweep(4, 90, 900);
      await walk.sweep(4, 40, 600);
      await walk.sweep(4, 90, 900);
      expect(rig.camera.detailRequests, hasLength(1));

      final off = _rig(
        settings: const CaneSettings(fallDetection: false, lookAhead: false),
      );
      final quiet = Walk(off);
      await quiet.sweep(16, 40, 600);
      await quiet.sweep(4, 90, 900);
      expect(off.engine.motion.state, MotionState.wideSweeping);
      expect(off.camera.detailRequests, isEmpty);
      expect(off.speech.texts, isNot(contains('Looking ahead.')));
    });
  });

  test(
    'camera bearings follow the sweep without a calibrated compass',
    () async {
      final detector = ScriptedDetector();
      final person = Detection(
        label: 'person',
        score: 0.9,
        box: const Rect.fromLTWH(0.47, 0.3, 0.06, 0.5),
      );
      var visible = false;
      detector.next = () async => visible ? [person] : const <Detection>[];
      final rig = Rig(detector: detector)..engine.start();
      final walk = Walk(rig);
      await walk.hold(const Duration(seconds: 3), calibrated: false);
      // An object at image centre is 35° to the walker's right.
      walk.heading = 35;
      visible = true;
      await walk.hold(const Duration(milliseconds: 500), calibrated: false);
      final seen = rig.engine.hazards.where((h) => h.label == 'person');
      expect(seen, isNotEmpty);
      expect(seen.first.bearingDeg, greaterThan(15));
      expect(seen.first.zone, Zone.right);
    },
  );

  group('sweep calibration', () {
    test('two steps, spoken, saved through the callback', () async {
      final saved = <SweepCalibration>[];
      final sensor = FakeSensorLink();
      final rig = Rig(sensor: sensor);
      final engine = GuidanceEngine(
        sensor: sensor,
        camera: rig.camera,
        settings: const CaneSettings(fallDetection: false),
        speech: rig.speech,
        clock: () => rig.now,
        onSweepCalibrated: saved.add,
      );
      addTearDown(engine.dispose);
      final walk = Walk(rig);
      expect(engine.startSweepCalibration(), isFalse);
      await walk.hold(const Duration(milliseconds: 200));
      engine.step();
      expect(engine.startSweepCalibration(), isTrue);
      expect(rig.speech.texts.last, contains('normally'));
      await walk.sweep(10, 40, 600);
      expect(engine.calibration!.step, CalibrationStep.wide);
      expect(rig.speech.texts.last, contains('wider'));
      await walk.sweep(10, 85, 900);
      expect(engine.calibration!.step, CalibrationStep.done);
      expect(saved.single.usualDeg, closeTo(40, 1));
      expect(saved.single.wideDeg, closeTo(85, 1));
      expect(rig.speech.texts.last, contains('Calibration saved'));
    });

    test('too similar, or nothing, fails with a reason', () async {
      final rig = Rig();
      final walk = Walk(rig);
      await walk.hold(const Duration(milliseconds: 200));
      expect(rig.engine.startSweepCalibration(), isTrue);
      await walk.sweep(10, 40, 600);
      await walk.sweep(10, 44, 600);
      expect(rig.engine.calibration!.problem, CalibrationProblem.notWider);
      expect(rig.speech.texts.last, contains('too close'));

      expect(rig.engine.startSweepCalibration(), isTrue);
      await walk.hold(const Duration(seconds: 26));
      expect(rig.engine.calibration!.problem, CalibrationProblem.tooFewStrokes);
    });

    test('a calibration narrows the wide threshold to this user', () {
      const c = SweepCalibration(usualDeg: 40, wideDeg: 70);
      final analyzer = MotionAnalyzer()..calibration = c;
      expect(analyzer.baselineDeg, 40);
      expect(analyzer.wideThresholdDeg(), closeTo(52.915, 1e-3));
      analyzer.reset();
      expect(analyzer.baselineDeg, 40);
      final json = const CaneSettings(sweepCalibration: c).toJson();
      expect(CaneSettings.fromJson(json).sweepCalibration, c);
      expect(
        CaneSettings.fromJson({
          'sweepCalibration': {'usualDeg': 50, 'wideDeg': 30},
        }).sweepCalibration,
        isNull,
      );
      expect(
        const CaneSettings(sweepCalibration: c)
            .copyWith(sweepCalibration: null)
            .sweepCalibration,
        isNull,
      );
    });
  });

  test('demo wide sweeps use detail capture for look-ahead', () {
    final h = Harness();
    h.run(const Duration(seconds: 12));
    expect(h.engine.motion.state, MotionState.sweeping);
    h.sim.sweepAmplitudeDeg = 45;
    h.runUntil(() => h.engine.lastLookAhead != null);
    expect(h.sim.detailRequests, 1);
    expect(h.speech.texts, contains('Looking ahead.'));
    expect(h.speech.texts.last, h.engine.lastLookAhead);
  });
}
