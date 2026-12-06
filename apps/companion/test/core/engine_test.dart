import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/app/controller.dart';
import 'package:naedim/core/guidance/engine.dart';
import 'package:naedim/core/protocol/tof_frame.dart';
import 'package:naedim/core/services/outputs.dart';
import 'package:naedim/core/model/events.dart';
import 'package:naedim/core/model/hazard.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/core/protocol/haptic_command.dart';
import 'package:naedim/core/sim/sim_world.dart';

import '../support/fakes.dart';
import '../support/harness.dart';

const _s = Duration(seconds: 1);
const _contact = CaneSettings(
  emergencyContactName: 'Mina',
  emergencyContactPhone: '+821055500142',
);

void main() {
  group('a walk through the city scenario', () {
    late Harness h;
    late List<String> said;
    late List<(Duration, String)> spoken;
    setUpAll(() {
      h = Harness()..run(_s * 58);
      // Remove one spoken line per look-ahead because a summary can repeat an alert's wording.
      final owed = <String, int>{};
      void owe(String text) => owed[text] = (owed[text] ?? 0) + 1;
      for (final e in h.engine.events) {
        if (e.type != EventType.system || e.detail == null) continue;
        if (e.title.startsWith('Look')) {
          owe('Looking ahead.');
          owe(e.detail!);
        }
      }
      spoken = [];
      for (final s in h.speech.said.reversed) {
        final left = owed[s.$2] ?? 0;
        if (left > 0) {
          owed[s.$2] = left - 1;
        } else {
          spoken.insert(0, s);
        }
      }
      said = [for (final (_, t) in spoken) t];
    });

    test('announces each kind of hazard it passes', () {
      expect(said.first, 'Guidance on.');
      expect(said, contains(startsWith('Obstacle ahead')));
      expect(said, contains(startsWith('Person on your right')));
      expect(said, contains(startsWith('Overhead obstacle ahead')));
      expect(said, contains(startsWith('Bicycle')));
      expect(said, contains(startsWith('Bench on your right')));
      expect(said, contains(startsWith('Drop-off ahead')));
      expect(said, contains('Stop. Drop-off ahead.'));
    });

    test('never mentions the car parked well off the path', () {
      expect(said.where((t) => t.startsWith('Car')), isEmpty);
    });

    test('stays quiet enough to listen to traffic', () {
      expect(said.length, lessThan(22));
      final times = [for (final (t, _) in spoken) t];
      for (var i = 1; i < times.length; i++) {
        final text = spoken[i].$2;
        if (text.startsWith('Stop')) continue;
        expect(
          times[i] - times[i - 1],
          greaterThanOrEqualTo(const Duration(milliseconds: 1400)),
          reason: 'too soon: "$text"',
        );
      }
    });

    test('logs what it said', () {
      final hazards = h.engine.events.where((e) => e.type == EventType.hazard);
      expect(hazards.length, said.length - 1);
      expect(hazards.any((e) => e.severity == Severity.danger), isTrue);
    });
  });

  test('says nothing on a path with nothing in the way', () {
    final h = Harness(scenario: scene([]))..run(_s * 30);
    expect(h.speech.texts, ['Guidance on.']);
    expect(h.engine.haptics.isSilent, isTrue);
    expect(h.engine.primary, isNull);
  });

  test('the pad command reaches the cane and names the right motor', () {
    final h = Harness(
      scenario: scene([
        SimObject(name: 'sign', x: -0.6, y: 6, radius: 0.25, zMin: 1.2),
      ]),
    );
    h.runUntil(() => h.engine.hazardIn(Zone.left) != null);
    h.runUntil(() => !h.engine.haptics.isSilent);
    h.run(const Duration(milliseconds: 300));
    final pad = h.sim.pad!;
    expect(pad.left, greaterThan(0));
    expect(pad.center, 0);
    expect(pad.right, 0);
    expect(pad.ttl, greaterThan(const Duration(milliseconds: 400)));
    expect(h.phone.played, isEmpty);
  });

  test('a stop alert fires all three motors, then points at the hazard', () {
    final h = Harness(
      scenario: scene([], drops: const [SimDropOff(y0: 6, y1: 30)]),
    );
    final patterns = <HapticPattern>{};
    var sawDirection = false;
    h.runUntil(() => h.engine.primary?.severity == Severity.danger);
    h.run(
      _s * 3,
      each: () {
        final c = h.engine.haptics;
        patterns.add(c.pattern);
        if (c.pattern == HapticPattern.fastPulse) {
          sawDirection |= c.center == 255 && c.left == 0 && c.right == 0;
        }
      },
    );
    expect(
      patterns,
      containsAll([HapticPattern.alarm, HapticPattern.fastPulse]),
    );
    expect(sawDirection, isTrue);
    expect(h.speech.texts, contains('Stop. Drop-off ahead.'));
  });

  test('a drop-off alert does not vanish as the walker reaches the edge', () {
    final h = Harness(
      scenario: scene([], drops: const [SimDropOff(y0: 6, y1: 30)]),
    );
    h.runUntil(() => h.engine.primary?.kind == HazardKind.dropOff);
    h.run(
      _s * 4,
      each: () {
        expect(h.engine.primary?.kind, HazardKind.dropOff);
      },
    );
    expect(h.engine.primary!.severity, Severity.danger);
  });

  test('overhead alerts persist after the obstacle leaves view', () {
    final h = Harness(
      scenario: scene([
        SimObject(name: 'sign', x: 0, y: 8, radius: 0.3, zMin: 1.4, zMax: 1.9),
      ]),
    );
    h.runUntil(() => h.engine.primary?.kind == HazardKind.overhead);
    final seenAt = h.now;
    var alertedFor = Duration.zero;
    h.run(
      _s * 6,
      each: () {
        if (h.engine.primary?.kind == HazardKind.overhead) {
          alertedFor = h.now - seenAt;
        }
      },
    );
    expect(alertedFor, greaterThan(const Duration(milliseconds: 1500)));
    expect(h.speech.texts, contains(startsWith('Overhead obstacle ahead')));
  });

  group('when a unit fails', () {
    // Move the person into pad range. The simulated walker keeps its distance.
    void stepInFront(Harness h) {
      final w = h.sim.world;
      w.objects.first
        ..x = w.walkerX
        ..y = w.walkerY + 0.6;
    }

    test('camera lost: says so and carries on with distances', () {
      final h = Harness(
        scenario: scene([
          SimObject(name: 'p', cameraLabel: 'person', x: 0, y: 9, radius: 0.25),
        ]),
      );
      h.run(_s * 2);
      h.sim.cameraPowered = false;
      h.runUntil(() => h.engine.mode == GuidanceMode.sensorOnly);
      expect(
        h.speech.texts,
        contains('Camera unit lost. Distance sensing still works.'),
      );
      h.runUntil(() => h.engine.primary != null);
      expect(h.engine.primary!.kind, HazardKind.obstacle);
      expect(h.engine.padReachable, isFalse);
      stepInFront(h);
      h.runUntil(() => h.phone.played.any((c) => !c.isSilent));
    });

    test('sensor lost: says so, and the camera unit pad carries on', () {
      final h = Harness(
        scenario: scene([
          SimObject(name: 'p', cameraLabel: 'person', x: 0, y: 9, radius: 0.25),
        ]),
      );
      h.run(_s * 2);
      h.sim.sensorPowered = false;
      h.runUntil(() => h.engine.mode == GuidanceMode.cameraOnly);
      expect(
        h.speech.texts,
        contains(
          'Sensor unit lost. Camera only. '
          'Drop-offs and falls will not be detected.',
        ),
        reason:
            'Fall detection runs on the sensor unit IMU. A unit-loss '
            'announcement names everything the loss turns off.',
      );
      h.runUntil(() => h.engine.primary != null);
      final p = h.engine.primary!;
      expect(p.kind, HazardKind.person);
      expect(p.distanceIsEstimate, isTrue);
      stepInFront(h);
      h.runUntil(() => h.sim.pad?.isSilent == false);
      expect(h.engine.padReachable, isTrue);
    });

    test('camera alone never says stop from a guessed distance', () {
      final h = Harness(
        scenario: scene([
          SimObject(name: 'p', cameraLabel: 'person', x: 0, y: 5, radius: 0.25),
        ]),
      );
      h.sim.sensorPowered = false;
      var worst = Severity.info;
      h.run(
        _s * 8,
        each: () {
          final s = h.engine.primary?.severity;
          if (s != null && s > worst) worst = s;
        },
      );
      expect(worst, greaterThanOrEqualTo(Severity.caution));
      expect(worst, lessThan(Severity.danger));
    });

    test('both lost: warns, and falls back to the phone vibrator', () {
      final h = Harness(
        scenario: scene([
          SimObject(name: 'wall', x: 0, y: 3, radius: 0.6, zMax: 2),
        ]),
      );
      h.runUntil(() => h.engine.primary != null);
      h.sim
        ..sensorPowered = false
        ..cameraPowered = false;
      h.runUntil(() => h.engine.mode == GuidanceMode.offline);
      expect(
        h.speech.texts,
        contains('Cane disconnected. No warnings from the phone.'),
      );
      expect(h.engine.padReachable, isFalse);
      h.run(_s);
      expect(h.engine.hazards, isEmpty);
      expect(h.engine.events.first.title, 'Cane disconnected');
    });

    test('recovers and says so when the unit comes back', () {
      final h = Harness(scenario: scene([]));
      h.sim.cameraPowered = false;
      h.runUntil(() => h.engine.mode == GuidanceMode.sensorOnly);
      h.sim.cameraPowered = true;
      h.runUntil(() => h.engine.mode == GuidanceMode.full);
      expect(h.speech.texts.last, 'Camera unit is back.');
    });

    test('a ToF that cannot see the ground raises no alarm', () {
      final h = Harness(scenario: scene([]));
      h.sim.tofRangeM = 0.9;
      h.run(_s * 5);
      expect(h.speech.texts, ['Guidance on.']);
      expect(h.engine.hazards, isEmpty);
    });

    test('low battery is spoken once per unit, and again after recovery', () {
      final h = Harness(scenario: scene([]));
      final units = <String, void Function(double)>{
        'Camera unit': (v) => h.sim.cameraBatteryPercent = v,
        'Sensor unit': (v) => h.sim.sensorBatteryPercent = v,
      };
      for (final MapEntry(key: unit, value: setBattery) in units.entries) {
        int spoken() => h.speech.texts
            .where((t) => t.startsWith('$unit battery low'))
            .length;
        setBattery(14);
        h.run(_s * 20);
        expect(spoken(), 1, reason: '$unit: once while low');
        setBattery(25);
        h.run(_s * 5);
        setBattery(14);
        h.run(_s * 5);
        expect(spoken(), 2, reason: '$unit: again after recovering above 20%');
      }
    });
  });

  group('settings', () {
    final person = scene([
      SimObject(name: 'p', cameraLabel: 'person', x: 0, y: 0.6, radius: 0.25),
    ]);

    test('speech off silences alerts but not the pad or the log', () {
      final h = Harness(
        scenario: person,
        settings: const CaneSettings(speechEnabled: false),
      );
      h.runUntil(() => h.sim.pad?.isSilent == false);
      expect(h.speech.texts, isEmpty);
      expect(h.engine.events.any((e) => e.type == EventType.hazard), isTrue);
    });

    test('muting people removes the name, never the obstacle', () {
      final h = Harness(
        scenario: scene([
          SimObject(name: 'p', cameraLabel: 'person', x: 0, y: 7, radius: 0.25),
        ]),
        settings: const CaneSettings(mutedKinds: {HazardKind.person}),
      );
      h.runUntil(() => h.engine.primary != null);
      h.run(_s * 3);
      expect(h.speech.texts.where((t) => t.contains('Person')), isEmpty);
      expect(h.speech.texts, contains(startsWith('Obstacle ahead')));
    });

    test('paused guidance sends nothing', () {
      final h = Harness(scenario: person, start: false);
      h.run(_s * 8);
      expect(h.speech.texts, isEmpty);
      expect(h.sim.pad, isNull);
      expect(h.engine.hazards, isEmpty);
    });

    test('pausing silences the pad at once', () {
      final h = Harness(scenario: person);
      h.runUntil(() => !h.engine.haptics.isSilent);
      h.engine.pause();
      h.run(const Duration(milliseconds: 100));
      expect(h.sim.pad!.isSilent, isTrue);
      expect(h.speech.texts.last, 'Guidance paused.');
    });
  });

  group('emergency', () {
    test(
      'a dropped cane starts a countdown, then contacts the contact',
      () async {
        final h = Harness(scenario: scene([]), settings: _contact);
        h.run(_s * 2);
        h.sim.dropCane();
        h.runUntil(() => h.engine.emergency is EmergencyCountdown);
        expect(h.now.inSeconds, inInclusiveRange(10, 12));
        expect(
          h.speech.texts.last,
          'The cane was dropped. Are you okay? Calling Mina in 30 seconds. '
          'Press I am okay to cancel.',
        );
        expect(h.engine.haptics.pattern, HapticPattern.sos);

        h.runUntil(() => h.engine.emergency is EmergencyActive);
        await Future<void>.delayed(Duration.zero);
        expect(h.dispatcher.calls.single.$1, 'Mina');
        expect(h.dispatcher.calls.single.$3, 'A possible fall was detected.');
        expect((h.engine.emergency as EmergencyActive).contacted, isTrue);
        expect(h.speech.texts, contains('Contacting Mina now.'));
        expect(h.speech.texts, containsAllInOrder(['5', '4', '3', '2', '1']));
      },
    );

    test('batched IMU readings detect a drop without an emergency contact', () {
      // Batch one second of IMU samples to simulate a throttled browser tab.
      final c = AppController(
        store: MemorySettingsStore(),
        services: Services(),
        settings: const CaneSettings(demoMode: true),
        autoTick: false,
      );
      addTearDown(c.dispose);
      for (var i = 0; i < 3; i++) {
        c.tick(_s);
      }
      c.engine.start();
      c.tick(_s);
      c.sim!.dropCane();
      for (var i = 0; i < 12; i++) {
        c.tick(_s);
      }
      expect(c.engine.emergency, isA<EmergencyCountdown>());
    });

    test('picking the cane up cancels the countdown', () {
      final h = Harness(scenario: scene([]), settings: _contact);
      h.run(_s * 2);
      h.sim.dropCane();
      h.runUntil(() => h.engine.emergency is EmergencyCountdown);
      h.run(_s * 3);
      h.sim.pickUpCane();
      h.runUntil(() => h.engine.emergency is NoEmergency);
      expect(h.speech.texts.last, 'Cane picked up. Cancelled.');
      h.run(_s * 40);
      expect(h.dispatcher.calls, isEmpty);
    });

    test('"I\'m okay" cancels and the pad goes quiet', () {
      final h = Harness(scenario: scene([]), settings: _contact);
      h.engine.triggerEmergency(EmergencyReason.manual);
      h.run(_s * 2);
      expect(h.engine.emergency, isA<EmergencyCountdown>());
      h.engine.cancelEmergency();
      h.run(_s * 10);
      expect(h.engine.emergency, isA<NoEmergency>());
      expect(h.dispatcher.calls, isEmpty);
      expect(h.sim.pad!.isSilent, isTrue);
    });

    test('SOS is a five second countdown and works with speech off', () async {
      final h = Harness(
        scenario: scene([]),
        settings: _contact.copyWith(speechEnabled: false),
      );
      h.engine.triggerEmergency(EmergencyReason.manual);
      expect(h.speech.texts.single, startsWith('Calling Mina in 5 seconds'));
      h.run(_s * 6);
      await Future<void>.delayed(Duration.zero);
      expect(h.engine.emergency, isA<EmergencyActive>());
      expect(h.dispatcher.calls, hasLength(1));
    });

    test('without a contact it still raises the alarm and says why', () async {
      final h = Harness(scenario: scene([]));
      h.engine.triggerEmergency(EmergencyReason.manual);
      h.run(_s * 6);
      await Future<void>.delayed(Duration.zero);
      expect(
        h.speech.texts,
        contains('No emergency contact is set. Help needed.'),
      );
      expect((h.engine.emergency as EmergencyActive).contacted, isFalse);
      h.run(_s * 20);
      expect(
        h.speech.texts.where((t) => t == 'Help needed.').length,
        greaterThanOrEqualTo(2),
      );
    });

    test(
      'a slow dispatch from a cancelled emergency cannot mark the next',
      () async {
        final h = Harness(scenario: scene([]), settings: _contact);
        final gate = Completer<DispatchResult>();
        h.dispatcher.pending = gate;
        h.engine.triggerEmergency(EmergencyReason.manual);
        h.run(_s * 6);
        expect((h.engine.emergency as EmergencyActive).contacted, isNull);
        h.engine.cancelEmergency();

        // Start a second countdown before the first dispatch replies.
        h.dispatcher.pending = null;
        h.engine.triggerEmergency(EmergencyReason.manual);
        h.run(_s * 2);
        gate.complete(DispatchResult.failed);
        await Future<void>.delayed(Duration.zero);
        expect(h.engine.emergency, isA<EmergencyCountdown>());
        expect(
          h.engine.events.map((e) => e.title),
          isNot(contains('Could not reach emergency contact')),
        );
      },
    );

    test('fall detection can be switched off', () {
      final h = Harness(
        scenario: scene([]),
        settings: const CaneSettings(fallDetection: false),
      );
      h.sim.dropCane();
      h.run(_s * 20);
      expect(h.engine.emergency, isA<NoEmergency>());
    });
  });

  test('a board that resends one frozen frame is treated as dead', () async {
    final sensor = FakeSensorLink();
    final camera = FakeCameraLink();
    var now = Duration.zero;
    final speech = RecordingSpeech();
    final engine = GuidanceEngine(
      sensor: sensor,
      camera: camera,
      settings: const CaneSettings(),
      speech: speech,
      clock: () => now,
    );
    final frozen = TofFrame(
      seq: 9,
      cols: 8,
      rows: 8,
      zones: Uint8List.fromList(List.filled(64, 60)),
    );
    void tick(TofFrame frame) {
      now += const Duration(milliseconds: 66);
      sensor.tof.add(frame);
      engine.step();
    }

    for (var i = 0; i < 10; i++) {
      tick(TofFrame(seq: i, cols: 8, rows: 8, zones: frozen.zones));
    }
    expect(engine.sensorAlive, isTrue);
    for (var i = 0; i < 40; i++) {
      tick(frozen);
    }
    expect(engine.sensorAlive, isFalse);
    engine.dispose();
  });

  test('a hazard that appears during an emergency is spoken after it', () {
    final h = Harness(
      scenario: scene([
        SimObject(name: 'wall', x: 0, y: 4.5, radius: 0.6, zMax: 2),
      ]),
      settings: _contact.copyWith(verbosity: Verbosity.minimal),
    );
    h.engine.triggerEmergency(EmergencyReason.manual);
    h.runUntil(() => h.engine.primary?.severity == Severity.warning);
    expect(h.speech.texts.where((t) => t.startsWith('Obstacle')), isEmpty);
    h.engine.cancelEmergency();
    h.run(_s);
    expect(h.speech.texts.where((t) => t.startsWith('Obstacle')), hasLength(1));
  });

  test('a cancelled emergency tells its dispatch to stand down', () async {
    final h = Harness(scenario: scene([]), settings: _contact);
    h.engine.triggerEmergency(EmergencyReason.manual);
    h.run(_s * 6);
    final wanted = h.dispatcher.stillWanted!;
    expect(wanted(), isTrue);
    h.engine.cancelEmergency();
    expect(wanted(), isFalse);
  });

  test('"around me" reads out what is tracked', () {
    final h = Harness(
      scenario: scene([
        SimObject(name: 'p', cameraLabel: 'person', x: 0.2, y: 9, radius: 0.25),
      ]),
    );
    expect(h.engine.describeScene(), contains('Nothing detected close ahead'));
    h.runUntil(() => h.engine.hazards.isNotEmpty);
    expect(h.engine.describeScene(), startsWith('Person ahead.'));
    h.engine.pause();
    expect(h.engine.describeScene(), 'Guidance is paused.');
  });

  test('"around me" calls the path clear once the ground is in view', () {
    final h = Harness(scenario: scene([]));
    h.runUntil(() => h.engine.tofAnalysis.pathGroundSeen);
    expect(h.engine.describeScene(), 'Nothing detected. Path looks clear.');
  });

  test('pad test reaches the cane even while paused', () async {
    final h = Harness(scenario: scene([]), start: false);
    expect(await h.engine.testPad({Zone.right}), isTrue);
    final pad = h.sim.pad!;
    expect([pad.left, pad.center, pad.right], [0, 0, 255]);
    expect(pad.pattern, HapticPattern.tick);
    h.sim
      ..sensorPowered = false
      ..cameraPowered = false;
    h.run(_s * 4);
    expect(await h.engine.testPad({Zone.right}), isFalse);
  });
}
