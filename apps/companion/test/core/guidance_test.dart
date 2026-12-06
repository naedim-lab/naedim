import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/guidance/announcer.dart';
import 'package:naedim/core/guidance/phrases.dart';
import 'package:naedim/core/guidance/policy.dart';
import 'package:naedim/core/guidance/tracker.dart';
import 'package:naedim/core/model/hazard.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/core/protocol/haptic_command.dart';

Duration ms(int v) => Duration(milliseconds: v);

Observation obs(
  HazardKind kind,
  double bearing,
  double d, {
  bool estimate = false,
  double confidence = 1,
  bool nearLimit = false,
}) => Observation(
  kind: kind,
  bearingDeg: bearing,
  distanceM: d,
  source: estimate ? HazardSource.camera : HazardSource.tof,
  label: kind.name,
  distanceIsEstimate: estimate,
  confidence: confidence,
  atNearLimit: nearLimit,
);

Hazard hazard(
  Severity s, {
  Zone zone = Zone.center,
  int id = 1,
  HazardKind kind = HazardKind.person,
  double d = 2,
  bool estimate = false,
  double closing = 0,
  HazardSource source = HazardSource.fused,
}) => Hazard(
  id: id,
  kind: kind,
  zone: zone,
  bearingDeg: 0,
  distanceM: d,
  closingSpeedMps: closing,
  severity: s,
  source: source,
  label: kind == HazardKind.dropOff ? 'drop-off' : kind.name,
  distanceIsEstimate: estimate,
  firstSeen: Duration.zero,
);

TrackedObject track(
  HazardKind kind,
  double bearing,
  double d, {
  double speed = 0,
  bool estimate = false,
  bool nearLimit = false,
  int forMs = 1000,
}) {
  final tracker = HazardTracker();
  for (var t = 0; t <= forMs; t += 66) {
    tracker.update(ms(t), [
      obs(
        kind,
        bearing,
        d - speed * t / 1000,
        estimate: estimate,
        nearLimit: nearLimit,
      ),
    ]);
  }
  return tracker.confirmed().single;
}

void main() {
  const s = CaneSettings();
  const policy = AlertPolicy();
  final at = ms(1000);

  group('tracker', () {
    test('needs two sightings, unless the ToF sees it within a metre', () {
      final far = HazardTracker()
        ..update(ms(0), [obs(HazardKind.obstacle, 0, 2)]);
      expect(far.confirmed(), isEmpty);
      far.update(ms(66), [obs(HazardKind.obstacle, 0, 2)]);
      expect(far.confirmed(), hasLength(1));

      final near = HazardTracker()
        ..update(ms(0), [obs(HazardKind.obstacle, 0, 0.7)]);
      expect(near.confirmed(), hasLength(1));
    });

    test('keeps identity as an object crosses zones', () {
      final tracker = HazardTracker();
      final seen = <Zone>{};
      int? id;
      for (var i = 0; i <= 40; i++) {
        final bearing = -27 + i * 54 / 40;
        tracker.update(ms(i * 66), [obs(HazardKind.obstacle, bearing, 2)]);
        final t = tracker.confirmed();
        if (t.isEmpty) continue;
        id ??= t.single.id;
        expect(t.single.id, id);
        seen.add(t.single.zone);
      }
      expect(seen, {Zone.left, Zone.center, Zone.right});
    });

    test('a reading on a zone boundary does not flicker', () {
      final tracker = HazardTracker();
      final zones = <Zone>[];
      for (var i = 0; i < 40; i++) {
        final lateral = 0.35 + (i.isEven ? 0.03 : -0.03);
        final bearing = lateral / 2 * 57.2958;
        tracker.update(ms(i * 66), [obs(HazardKind.obstacle, bearing, 2)]);
        if (tracker.confirmed().isNotEmpty) {
          zones.add(tracker.confirmed().single.zone);
        }
      }
      expect(zones.toSet(), hasLength(1));
    });

    test('measures closing speed', () {
      final t = track(HazardKind.obstacle, 0, 3, speed: 1.2, forMs: 1500);
      expect(t.closingSpeedMps, closeTo(1.2, 0.25));
    });

    test('a ToF return near a camera object takes its name', () {
      final tracker = HazardTracker()
        ..update(ms(0), [obs(HazardKind.obstacle, 2, 1.5)])
        ..update(ms(66), [obs(HazardKind.person, 3, 1.5)])
        ..update(ms(132), [obs(HazardKind.obstacle, 2, 1.45)]);
      final t = tracker.confirmed().single;
      expect(t.kind, HazardKind.person);
      expect(t.source, HazardSource.fused);
    });

    test('a name the camera stops confirming is withdrawn', () {
      final tracker = HazardTracker()
        ..update(ms(0), [obs(HazardKind.person, 0, 1.5)]);
      for (var t = 66; t <= 2000; t += 66) {
        tracker.update(ms(t), [obs(HazardKind.obstacle, 0, 1.5)]);
      }
      expect(tracker.confirmed().single.kind, HazardKind.obstacle);
    });

    test('a switch from guessed to measured range is not read as motion', () {
      final tracker = HazardTracker();
      for (var t = 0; t < 600; t += 200) {
        tracker.update(ms(t), [obs(HazardKind.person, 0, 4, estimate: true)]);
      }
      tracker.update(ms(600), [obs(HazardKind.person, 0, 2.2)]);
      final t = tracker.confirmed().single;
      expect(t.distanceM, 2.2);
      expect(t.closingSpeedMps, 0);
    });

    test('camera sightings do not keep a stale ToF distance alive', () {
      final tracker = HazardTracker();
      for (var t = 0; t <= 400; t += 66) {
        tracker.update(ms(t), [obs(HazardKind.person, 0, 1.5)]);
      }
      for (var t = 600; t <= 3000; t += 200) {
        tracker.update(ms(t), [obs(HazardKind.person, 0, 6, estimate: true)]);
      }
      final t = tracker.confirmed().single;
      expect(t.distanceIsEstimate, isTrue);
      expect(t.distanceM, closeTo(6, 0.2));
      expect(t.source, HazardSource.camera);
    });

    test('ordinary tracks expire quickly, overhead ones coast', () {
      final plain = HazardTracker();
      final overhead = HazardTracker();
      for (var t = 0; t <= 660; t += 66) {
        plain.update(ms(t), [obs(HazardKind.obstacle, 0, 3 - t / 1000)]);
        overhead.update(ms(t), [obs(HazardKind.overhead, 0, 3 - t / 1000)]);
      }
      for (var t = 726; t <= 1700; t += 66) {
        plain.prune(ms(t));
        overhead.prune(ms(t));
      }
      expect(plain.confirmed(), isEmpty);
      final coasting = overhead.confirmed().single;
      expect(coasting.coasting, isTrue);
      expect(coasting.distanceM, lessThan(2.2));
      for (var t = 1766; t <= 4000; t += 66) {
        overhead.prune(ms(t));
      }
      expect(overhead.confirmed(), isEmpty);
    });

    test('rough and exact tracks of one object merge', () {
      final tracker = HazardTracker();
      for (var t = 0; t <= 400; t += 200) {
        tracker.update(ms(t), [
          obs(HazardKind.person, 30, 3.5, estimate: true),
        ]);
      }
      for (var t = 460; t <= 700; t += 66) {
        tracker.update(ms(t), [
          obs(HazardKind.person, 22, 1.9),
          obs(HazardKind.person, 30, 3.5, estimate: true),
        ]);
      }
      expect(tracker.confirmed(), hasLength(1));
      expect(tracker.confirmed().single.distanceIsEstimate, isFalse);
    });
  });

  group('severity', () {
    Severity of(TrackedObject t) => policy.assess(t, s, at);

    test('rises as an obstacle ahead gets closer', () {
      expect(of(track(HazardKind.obstacle, 0, 3.2)), Severity.info);
      expect(of(track(HazardKind.obstacle, 0, 2.2)), Severity.caution);
      expect(of(track(HazardKind.obstacle, 0, 1.8)), Severity.warning);
      expect(of(track(HazardKind.obstacle, 0, 1.3)), Severity.danger);
    });

    test('things beside the path never exceed caution by distance', () {
      expect(of(track(HazardKind.obstacle, 40, 0.9)), Severity.caution);
      expect(of(track(HazardKind.obstacle, 40, 2.4)), Severity.info);
    });

    test('overhead obstacles are bumped up: the cane tip will miss them', () {
      expect(of(track(HazardKind.overhead, 0, 2.2)), Severity.warning);
    });

    test('drop-offs are at least a warning, and danger when close', () {
      expect(of(track(HazardKind.dropOff, 0, 2.4)), Severity.warning);
      expect(of(track(HazardKind.dropOff, 0, 1.0)), Severity.danger);
      expect(
        of(track(HazardKind.dropOff, 0, 1.6, nearLimit: true)),
        Severity.danger,
      );
    });

    test('the camera warns within 2 m but never says stop', () {
      expect(
        of(track(HazardKind.person, 0, 0.5, estimate: true)),
        Severity.warning,
      );
      expect(
        of(track(HazardKind.person, 0, 1.9, estimate: true)),
        Severity.warning,
      );
      expect(
        of(track(HazardKind.person, 0, 2.2, estimate: true)),
        Severity.caution,
      );
    });

    test('walking straight at something raises it early', () {
      expect(
        of(track(HazardKind.obstacle, 0, 3.4, speed: 1.25, forMs: 800)),
        Severity.warning,
      );
    });

    test('a parked car off to the side stays quiet as you walk past', () {
      final car = track(
        HazardKind.vehicle,
        28,
        7,
        speed: 1.25,
        estimate: true,
        forMs: 1200,
      );
      expect(car.lateralM.abs(), greaterThan(1.3));
      expect(of(car), Severity.info);
    });

    test('a vehicle bearing down is a warning from far off', () {
      final car = track(
        HazardKind.vehicle,
        0,
        14,
        speed: 6,
        estimate: true,
        forMs: 1200,
      );
      expect(of(car), Severity.warning);
    });

    test('a cyclist passing close by is a warning, not a stop', () {
      final bike = track(
        HazardKind.cyclist,
        -14,
        9,
        speed: 5,
        estimate: true,
        forMs: 1000,
      );
      expect(of(bike), Severity.warning);
    });

    test('a longer alert range reaches farther', () {
      final t = track(HazardKind.obstacle, 0, 3.2);
      expect(
        policy.assess(t, s.copyWith(alertRangeM: 4), at),
        Severity.caution,
      );
    });
  });

  group('haptics', () {
    const composer = HapticComposer();

    test('silent with nothing to report', () {
      expect(composer.compose([], HapticStrength.medium).isSilent, isTrue);
      expect(
        composer.compose([
          hazard(Severity.info),
        ], HapticStrength.medium).isSilent,
        isTrue,
      );
    });

    test('rings only within 1 m by camera or 0.5 m by ToF', () {
      bool rings(
        double d, {
        Severity severity = Severity.warning,
        HazardSource source = HazardSource.tof,
        HazardKind kind = HazardKind.obstacle,
      }) => !composer.compose([
        hazard(
          severity,
          d: d,
          estimate: source == HazardSource.camera,
          source: source,
          kind: kind,
        ),
      ], HapticStrength.medium).isSilent;
      expect(rings(1.0, source: HazardSource.camera), isTrue);
      expect(rings(1.1, source: HazardSource.camera), isFalse);
      // Use the ToF threshold even though the camera named the obstacle.
      expect(rings(0.8, source: HazardSource.fused), isFalse);
      expect(rings(0.5), isTrue);
      expect(rings(0.6), isFalse);
      expect(rings(1.5, kind: HazardKind.dropOff), isTrue);
    });

    test('the ring ranges come from settings', () {
      HapticCommand at(double d, {required bool estimate}) => composer.compose(
        [
          hazard(
            Severity.warning,
            d: d,
            estimate: estimate,
            source: estimate ? HazardSource.camera : HazardSource.tof,
          ),
        ],
        HapticStrength.medium,
        cameraRingM: 2,
        tofRingM: 0.8,
      );
      expect(at(1.8, estimate: true).isSilent, isFalse);
      expect(at(2.2, estimate: true).isSilent, isTrue);
      expect(at(0.7, estimate: false).isSilent, isFalse);
      expect(at(0.9, estimate: false).isSilent, isTrue);
    });

    test('danger rings at once, beyond the ring range', () {
      HapticCommand danger(HazardSource source) => composer.compose(
        [hazard(Severity.danger, d: 1.2, source: source)],
        HapticStrength.medium,
        dangerFor: Duration.zero,
      );
      expect(danger(HazardSource.fused).pattern, HapticPattern.alarm);
      expect(danger(HazardSource.tof).pattern, HapticPattern.alarm);
    });

    test('drives the motor for the hazard\'s zone', () {
      final c = composer.compose([
        hazard(Severity.caution, d: 0.4, zone: Zone.left),
      ], HapticStrength.medium);
      expect(c.left, greaterThan(0));
      expect(c.center, 0);
      expect(c.right, 0);
      expect(c.pattern, HapticPattern.slowPulse);
    });

    test('warning is stronger and faster than caution', () {
      final caution = composer.compose([
        hazard(Severity.caution, d: 0.4),
      ], HapticStrength.medium);
      final warning = composer.compose([
        hazard(Severity.warning, d: 0.4),
      ], HapticStrength.medium);
      expect(warning.center, greaterThan(caution.center));
      expect(warning.pattern, HapticPattern.fastPulse);
    });

    test('strength scales caution and warning but never danger', () {
      int level(Severity sev, HapticStrength st) => composer
          .compose([hazard(sev, d: 0.4)], st, dangerFor: ms(900))
          .center;
      expect(
        level(Severity.warning, HapticStrength.low),
        lessThan(level(Severity.warning, HapticStrength.high)),
      );
      expect(level(Severity.danger, HapticStrength.low), 255);
    });

    test('danger opens with all three motors, then shows direction', () {
      final hazards = [hazard(Severity.danger, d: 0.4, zone: Zone.right)];
      final burst = composer.compose(
        hazards,
        HapticStrength.medium,
        dangerFor: ms(100),
      );
      expect([burst.left, burst.center, burst.right], [255, 255, 255]);
      expect(burst.pattern, HapticPattern.alarm);

      final after = composer.compose(
        hazards,
        HapticStrength.medium,
        dangerFor: ms(900),
      );
      expect([after.left, after.center, after.right], [0, 0, 255]);

      final again = composer.compose(
        hazards,
        HapticStrength.medium,
        dangerFor: ms(2100),
      );
      expect(again.pattern, HapticPattern.alarm);
    });
  });

  group('announcer', () {
    test('speaks a new hazard once, not on every frame', () {
      final a = Announcer();
      final h = [hazard(Severity.caution)];
      expect(a.pick(h, s, ms(0)), isNotNull);
      for (var t = 66; t < 6000; t += 66) {
        expect(a.pick(h, s, ms(t)), isNull);
      }
    });

    test('speaks again when it gets worse', () {
      final a = Announcer()..pick([hazard(Severity.caution)], s, ms(0));
      expect(a.pick([hazard(Severity.warning)], s, ms(2000)), isNotNull);
    });

    test('danger cuts through the gap between alerts', () {
      final a = Announcer()..pick([hazard(Severity.caution, id: 1)], s, ms(0));
      expect(
        a.pick([hazard(Severity.warning, id: 2, zone: Zone.left)], s, ms(300)),
        isNull,
      );
      expect(
        a.pick([hazard(Severity.danger, id: 3, zone: Zone.right)], s, ms(400)),
        isNotNull,
      );
    });

    test('two stop alerts do not talk over each other', () {
      final a = Announcer();
      final both = [
        hazard(Severity.danger, id: 1, kind: HazardKind.dropOff),
        hazard(
          Severity.danger,
          id: 2,
          kind: HazardKind.vehicle,
          zone: Zone.left,
        ),
      ];
      final spoken = [
        for (var t = 0; t <= 4000; t += 66)
          if (a.pick(both, s, ms(t)) case final h?) (t, h.id),
      ];
      expect(spoken.map((e) => e.$2), [1, 2]);
      expect(spoken[1].$1 - spoken[0].$1, greaterThanOrEqualTo(2400));
    });

    test('danger repeats every few seconds while it lasts', () {
      final a = Announcer();
      final h = [hazard(Severity.danger)];
      final spoken = [
        for (var t = 0; t <= 15000; t += 100)
          if (a.pick(h, s, ms(t)) != null) t,
      ];
      expect(spoken, [0, 5000, 10000, 15000]);
    });

    /// Recreate the same obstacle under a new label and track every 400 ms.
    List<int> renamed(Severity severity, List<HazardKind> kinds) {
      final a = Announcer();
      return [
        for (var t = 0; t <= 15000; t += 100)
          if (a.pick(
                [
                  hazard(
                    severity,
                    id: t ~/ 400,
                    kind: kinds[t ~/ 400 % kinds.length],
                  ),
                ],
                s,
                ms(t),
              ) !=
              null)
            t,
      ];
    }

    test('a stop renamed every moment is still one stop', () {
      expect(
        renamed(Severity.danger, [
          HazardKind.obstacle,
          HazardKind.seating,
          HazardKind.person,
          HazardKind.streetFixture,
        ]),
        [0, 5000, 10000, 15000],
      );
    });

    test('a renamed fixture does not chatter below danger either', () {
      expect(
        renamed(Severity.warning, [
          HazardKind.seating,
          HazardKind.streetFixture,
        ]),
        [0, 5000, 10000, 15000],
      );
    });

    test('getting worse breaks through a rename at once', () {
      final a = Announcer()
        ..pick([hazard(Severity.warning, kind: HazardKind.seating)], s, ms(0));
      final worse = [hazard(Severity.danger, id: 2, kind: HazardKind.obstacle)];
      expect(a.pick(worse, s, ms(100)), isNotNull);
    });

    test('an escalation to warning keeps the shorter gap', () {
      final a = Announcer()..pick([hazard(Severity.caution)], s, ms(0));
      final worse = [hazard(Severity.warning)];
      expect(a.pick(worse, s, ms(1400)), isNull);
      expect(a.pick(worse, s, ms(1500)), isNotNull);
    });

    test('a stop for something else is not taken for a rename', () {
      for (final kind in [HazardKind.dropOff, HazardKind.overhead]) {
        final a = Announcer()
          ..pick(
            [hazard(Severity.danger, kind: HazardKind.obstacle)],
            s,
            ms(0),
          );
        final other = [hazard(Severity.danger, id: 2, kind: kind)];
        expect(a.pick(other, s, ms(2400)), isNotNull, reason: kind.name);
      }
      final a = Announcer()..pick([hazard(Severity.warning)], s, ms(0));
      final side = [hazard(Severity.warning, id: 2, zone: Zone.left)];
      expect(a.pick(side, s, ms(2400)), isNotNull);
    });

    test('a vehicle is announced soon after a fixture in the same place', () {
      final a = Announcer()
        ..pick(
          [hazard(Severity.warning, kind: HazardKind.streetFixture)],
          s,
          ms(0),
        );
      final car = [hazard(Severity.warning, id: 2, kind: HazardKind.vehicle)];
      expect(a.pick(car, s, ms(2400)), isNotNull);
    });

    test('brief mode skips cautions; full mode repeats them', () {
      final brief = s.copyWith(verbosity: Verbosity.minimal);
      expect(
        Announcer().pick([hazard(Severity.caution)], brief, ms(0)),
        isNull,
      );
      expect(
        Announcer().pick([hazard(Severity.warning)], brief, ms(0)),
        isNotNull,
      );

      final full = s.copyWith(verbosity: Verbosity.detailed);
      final a = Announcer()..pick([hazard(Severity.caution)], full, ms(0));
      expect(a.pick([hazard(Severity.caution)], full, ms(10500)), isNotNull);
    });

    test('a track that flickers out and back is not announced twice', () {
      final a = Announcer()..pick([hazard(Severity.caution, id: 1)], s, ms(0));
      a.pick([], s, ms(500));
      expect(a.pick([hazard(Severity.caution, id: 2)], s, ms(2500)), isNull);
    });

    test('picks the most severe hazard first', () {
      final a = Announcer();
      final picked = a.pick(
        [
          hazard(Severity.warning, id: 1),
          hazard(Severity.caution, id: 2, zone: Zone.left),
        ],
        s,
        ms(0),
      );
      expect(picked!.id, 1);
    });
  });

  group('phrases', () {
    test('distances are rounded the way people say them', () {
      const m = DistanceUnit.meters;
      expect(Phrases.distance(0.4, m), 'very close');
      expect(Phrases.distance(1.1, m), '1 meter');
      expect(Phrases.distance(1.6, m), '1.5 meters');
      expect(Phrases.distance(2.1, m), '2 meters');
      expect(Phrases.distance(7.4, m), '7 meters');
      expect(Phrases.distance(2, DistanceUnit.feet), '7 feet');
      expect(Phrases.distance(0.5, DistanceUnit.feet), 'very close');
    });

    test('spoken alerts name what and where, never how far', () {
      expect(
        Phrases.spoken(hazard(Severity.warning, d: 2.1), s),
        'Person ahead.',
      );
      expect(
        Phrases.spoken(hazard(Severity.danger, kind: HazardKind.dropOff), s),
        'Stop. Drop-off ahead.',
      );
      expect(
        Phrases.spoken(
          hazard(Severity.caution, zone: Zone.left, d: 6.2, estimate: true),
          s,
        ),
        'Person on your left.',
      );
      expect(
        Phrases.spoken(
          hazard(Severity.warning),
          s.copyWith(verbosity: Verbosity.minimal),
        ),
        'Person ahead.',
      );
      expect(
        Phrases.spoken(
          hazard(Severity.warning, d: 6, closing: 4),
          s.copyWith(verbosity: Verbosity.detailed),
        ),
        'Person ahead, approaching.',
      );
    });
  });

  test('settings survive a round trip and tolerate junk', () {
    final original = s.copyWith(
      alertRangeM: 3.5,
      cameraRingM: 1.5,
      tofRingM: 0.3,
      verbosity: Verbosity.detailed,
      mutedKinds: {HazardKind.seating, HazardKind.animal},
      emergencyContactName: 'Mina',
      emergencyContactPhone: '+82 10 5550 0142',
      theme: ThemeChoice.light,
      unit: DistanceUnit.feet,
      onboarded: true,
      demoMode: false,
    );
    final back = CaneSettings.fromJson(original.toJson());
    expect(back.toJson(), original.toJson());

    final junk = CaneSettings.fromJson({
      'alertRangeM': 900,
      'cameraRingM': 99,
      'tofRingM': -1,
      'verbosity': 'shouting',
      'mutedKinds': ['dropOff', 'person', 7],
      'speechRate': 'fast',
      'emergencyCountdownS': -4,
    });
    expect(junk.alertRangeM, 4);
    expect(junk.cameraRingM, 3);
    expect(junk.tofRingM, 0.2);
    expect(junk.verbosity, Verbosity.standard);
    expect(junk.mutedKinds, {HazardKind.person});
    expect(junk.speechRate, 0.55);
    expect(junk.emergencyCountdownS, 10);
  });
}
