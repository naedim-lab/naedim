import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/model/hazard.dart';
import 'package:naedim/core/perception/detection.dart';
import 'package:naedim/core/perception/fall_detector.dart';
import 'package:naedim/core/perception/geometry.dart';
import 'package:naedim/core/perception/tof_analyzer.dart';
import 'package:naedim/core/protocol/imu_sample.dart';
import 'package:naedim/core/protocol/tof_frame.dart';
import 'package:naedim/core/sim/sim_cane.dart';
import 'package:naedim/core/sim/sim_world.dart';

const g = CaneGeometry();

TofFrame render(
  SimWorld world, {
  double pitch = -8,
  double yaw = 0,
  double range = 3.4,
}) => TofFrame(
  seq: 0,
  cols: 8,
  rows: 8,
  zones: Uint8List.fromList([
    for (final r in renderTofZones(
      world,
      g,
      pitchDeg: pitch,
      yawDeg: yaw,
      maxRange: range,
    ))
      TofFrame.encodeRange(r),
  ]),
);

SimWorld worldWith(
  List<SimObject> objects, {
  List<SimDropOff> drops = const [],
}) => SimWorld(
  SimScenario(
    id: 't',
    length: 100,
    objects: () => [for (final o in objects) o.clone()],
    dropOffs: drops,
  ),
);

void main() {
  const analyzer = TofAnalyzer();

  group('geometry', () {
    test('rays point where the angles say', () {
      final ahead = rayDirection(azimuthDeg: 0, elevationDeg: 0);
      expect(ahead.y, closeTo(1, 1e-9));
      expect(rayDirection(azimuthDeg: 30, elevationDeg: 0).x, greaterThan(0));
      expect(rayDirection(azimuthDeg: 0, elevationDeg: 20).z, greaterThan(0));
      expect(
        rayDirection(azimuthDeg: 0, elevationDeg: 0, pitchDeg: -10).z,
        lessThan(0),
      );
      expect(
        rayDirection(azimuthDeg: 0, elevationDeg: 0, yawDeg: 15).x,
        greaterThan(0),
      );
    });

    test('wrapDeg keeps angles in (-180, 180]', () {
      expect(wrapDeg(190), -170);
      expect(wrapDeg(-190), 170);
      expect(wrapDeg(360), 0);
    });

    test('sweep tracker separates heading from sweep', () {
      final sweep = SweepTracker();
      double? offset;
      for (var ms = 0; ms <= 10000; ms += 40) {
        final phase = ms / 1000 * 2 * 3.14159265 * 0.85;
        final swing = 14 * _sin(phase);
        sweep.update(45 + swing, Duration(milliseconds: ms));
        offset = sweep.offsetDeg - swing;
      }
      expect(sweep.bodyHeadingDeg, closeTo(45, 3));
      expect(offset!.abs(), lessThan(3));
    });

    test('sweep tracker handles the 359 to 0 wrap', () {
      final sweep = SweepTracker();
      for (var ms = 0; ms <= 5000; ms += 40) {
        final h = (ms ~/ 40).isEven ? 356.0 : 4.0;
        sweep.update(h, Duration(milliseconds: ms));
      }
      final body = sweep.bodyHeadingDeg!;
      expect(wrapDeg(body).abs(), lessThan(5));
    });
  });

  group('ToF at the cane tip', () {
    const tip = TofAnalyzer(geometry: CaneGeometry.caneTip);
    // Use the Nano's single-zone layout: rows 6–7, columns 3–4.
    TofFrame single(int zone) {
      final zones = Uint8List.fromList(List.filled(64, TofFrame.invalid));
      for (final r in [6, 7]) {
        for (final c in [3, 4]) {
          zones[r * 8 + c] = zone;
        }
      }
      return TofFrame(seq: 0, cols: 8, rows: 8, zones: zones);
    }

    test('a stone half a metre ahead is an obstacle', () {
      final a = tip.analyze(
        single(TofFrame.encodeRange(0.5)),
        pitchDeg: CaneGeometry.caneTip.mountPitchDeg,
      );
      expect(a.observations.single.kind, HazardKind.obstacle);
      expect(a.observations.single.distanceM, closeTo(0.5, 0.05));
    });

    test('tilted up it does not expect the ground, and nothing is clear', () {
      final a = tip.analyze(
        single(TofFrame.noTarget),
        pitchDeg: CaneGeometry.caneTip.mountPitchDeg,
      );
      expect(a.observations, isEmpty);
      expect(a.groundInView, isFalse);
      expect(a.pathGroundSeen, isFalse);
    });

    test('returns beyond a metre are ignored', () {
      final a = tip.analyze(
        single(TofFrame.encodeRange(1.6)),
        pitchDeg: CaneGeometry.caneTip.mountPitchDeg,
      );
      expect(a.observations, isEmpty);
    });

    test('a downward tilt still classifies the floor as ground', () {
      // From 5 cm high, these lower rays hit the floor 0.22–0.28 m away.
      final a = tip.analyze(single(TofFrame.encodeRange(0.26)), pitchDeg: -2);
      expect(a.groundInView, isTrue);
      expect(a.observations, isEmpty);
      expect(a.groundSeen, isTrue);
    });
  });

  group('TofAnalyzer', () {
    test('flat ground is ground and nothing else', () {
      final a = analyzer.analyze(render(worldWith([])), pitchDeg: -8);
      expect(a.observations, isEmpty);
      expect(a.groundSeen, isTrue);
      expect(a.cells.where((c) => c == CellKind.ground), isNotEmpty);
    });

    test('a pole dead ahead is an obstacle ahead at the right distance', () {
      final world = worldWith([
        SimObject(name: 'pole', x: 0, y: 2, radius: 0.08, zMax: 2.5),
      ]);
      final a = analyzer.analyze(render(world), pitchDeg: -8);
      final o = a.observations.single;
      expect(o.kind, HazardKind.obstacle);
      expect(g.zoneForLateral(o.lateralM), Zone.center);
      expect(o.distanceM, closeTo(1.92, 0.12));
    });

    test('obstacles off to one side land in that zone', () {
      for (final (x, zone) in [(-0.8, Zone.left), (0.8, Zone.right)]) {
        final world = worldWith([
          SimObject(name: 'bin', x: x, y: 1.8, radius: 0.2, zMax: 1.0),
        ]);
        final a = analyzer.analyze(render(world), pitchDeg: -8);
        expect(a.observations, hasLength(1), reason: 'x=$x');
        expect(g.zoneForLateral(a.observations.single.lateralM), zone);
      }
    });

    test('something only at head height is overhead', () {
      final world = worldWith([
        SimObject(
          name: 'branch',
          x: 0,
          y: 2.6,
          radius: 0.5,
          zMin: 1.35,
          zMax: 1.9,
        ),
      ]);
      final a = analyzer.analyze(render(world), pitchDeg: -8);
      expect(a.observations.map((o) => o.kind), contains(HazardKind.overhead));
      expect(
        a.observations.map((o) => o.kind),
        isNot(contains(HazardKind.obstacle)),
      );
    });

    test('something above the walker\'s head is ignored', () {
      final world = worldWith([
        SimObject(
          name: 'awning',
          x: 0,
          y: 2.4,
          radius: 0.8,
          zMin: 2.2,
          zMax: 2.6,
        ),
      ]);
      final a = analyzer.analyze(render(world), pitchDeg: -8);
      expect(a.observations, isEmpty);
    });

    test('ground that ends is a drop-off', () {
      final world = worldWith(
        [],
        drops: const [SimDropOff(y0: 1.5, y1: 9, depth: 0.6)],
      );
      final a = analyzer.analyze(render(world), pitchDeg: -8);
      final o = a.observations.single;
      expect(o.kind, HazardKind.dropOff);
      expect(o.distanceM, inInclusiveRange(1.5, 2.0));
      expect(o.atNearLimit, isFalse);
    });

    test('a sensor that returns nothing is blind, not at a cliff', () {
      final frame = TofFrame(seq: 0, cols: 8, rows: 8, zones: Uint8List(64));
      final a = analyzer.analyze(frame, pitchDeg: -8);
      expect(a.observations, isEmpty);
      expect(a.groundSeen, isFalse);

      final invalid = TofFrame(
        seq: 0,
        cols: 8,
        rows: 8,
        zones: Uint8List.fromList(List.filled(64, TofFrame.invalid)),
      );
      expect(analyzer.analyze(invalid, pitchDeg: -8).observations, isEmpty);
    });

    test('long readings with no ground anywhere do not invent a drop-off', () {
      final world = worldWith(
        [],
        drops: const [SimDropOff(y0: 0.3, y1: 9, depth: 0.6)],
      );
      final frame = render(world);
      expect(analyzer.analyze(frame, pitchDeg: -8).observations, isEmpty);
      final known = analyzer.analyze(frame, pitchDeg: -8, dropOffKnown: true);
      expect(known.observations.single.kind, HazardKind.dropOff);
      expect(known.observations.single.atNearLimit, isTrue);
    });

    test('a wrong pitch reading does not turn the pavement into a wall', () {
      final a = analyzer.analyze(render(worldWith([])), pitchDeg: -11);
      expect(
        a.observations.where((o) => o.kind == HazardKind.obstacle),
        isEmpty,
      );
    });

    test('sweep correction keeps a pole ahead while the cane swings', () {
      final world = worldWith([
        SimObject(name: 'pole', x: 0, y: 2, radius: 0.08, zMax: 2.5),
      ]);
      for (final yaw in [-14.0, 14.0]) {
        final frame = render(world, yaw: yaw);
        final corrected = analyzer.analyze(frame, pitchDeg: -8, sweepDeg: yaw);
        expect(
          g.zoneForLateral(corrected.observations.single.lateralM),
          Zone.center,
          reason: 'yaw $yaw',
        );
        final raw = analyzer.analyze(frame, pitchDeg: -8);
        expect(
          g.zoneForLateral(raw.observations.single.lateralM),
          isNot(Zone.center),
          reason: 'without correction the pole appears off to one side',
        );
      }
    });

    test('a branch above a low wall is reported as well as the wall', () {
      final world = worldWith([
        SimObject(name: 'wall', x: 0, y: 2.0, radius: 0.3, zMax: 0.6),
        SimObject(
          name: 'branch',
          x: 0,
          y: 2.9,
          radius: 0.5,
          zMin: 1.35,
          zMax: 1.9,
        ),
      ]);
      final kinds = analyzer
          .analyze(render(world), pitchDeg: -8)
          .observations
          .map((o) => o.kind);
      expect(kinds, containsAll([HazardKind.obstacle, HazardKind.overhead]));
    });

    test('a wall from floor to head height is one obstacle, not two', () {
      final world = worldWith([
        SimObject(name: 'wall', x: 0, y: 2.6, radius: 0.6, zMax: 2.2),
      ]);
      final center = analyzer
          .analyze(render(world), pitchDeg: -8)
          .observations
          .where((o) => g.zoneForLateral(o.lateralM) == Zone.center);
      expect(center.map((o) => o.kind), [HazardKind.obstacle]);
    });

    test('ground off to one side is not ground in the path', () {
      final frame = render(worldWith([]));
      for (var r = 0; r < 8; r++) {
        for (var c = 1; c < 7; c++) {
          frame.zones[r * 8 + c] = TofFrame.noTarget;
        }
      }
      final a = analyzer.analyze(frame, pitchDeg: -8);
      expect(a.groundSeen, isTrue);
      expect(a.pathGroundSeen, isFalse);
      expect(
        analyzer.analyze(render(worldWith([])), pitchDeg: -8).pathGroundSeen,
        isTrue,
      );
    });

    test('an obstacle straddling a zone boundary is still reported', () {
      // Place matching returns on opposite sides of the Left/Ahead boundary.
      final frame = render(worldWith([]));
      final a0 = analyzer.analyze(frame, pitchDeg: -8);
      expect(a0.observations, isEmpty);
      for (final c in [1, 2]) {
        frame.zones[3 * 8 + c] = TofFrame.encodeRange(1.2);
      }
      final a = analyzer.analyze(frame, pitchDeg: -8);
      expect(a.observations.single.kind, HazardKind.obstacle);
      expect(a.observations.single.distanceM, closeTo(1.2, 0.05));
    });

    test('one stray short reading is not an obstacle', () {
      final frame = render(worldWith([]));
      frame.zones[3 * 8 + 4] = TofFrame.encodeRange(0.9);
      expect(analyzer.analyze(frame, pitchDeg: -8).observations, isEmpty);
    });
  });

  group('camera', () {
    const projector = CameraProjector();
    Detection det(String label, Rect box, [double score = 0.8]) =>
        Detection(label: label, score: score, box: box);

    test('the distance shown on a box is the one guidance uses', () {
      const d = Detection(
        label: 'person',
        score: 0.9,
        box: Rect.fromLTWH(0.4, 0.3, 0.2, 0.4),
        modelDistanceM: 4,
      );
      final shown = projector.estimateDistanceM(d);
      expect(shown, isNotNull);
      expect(
        projector.project([d]).single.observation.distanceM,
        closeTo(shown!, 1e-9),
      );
      expect(projector.estimateDistanceM(det('kite', d.box)), isNull);
    });

    test('ignores classes that are not hazards and weak detections', () {
      final out = projector.project([
        det('kite', const Rect.fromLTWH(0.4, 0.4, 0.2, 0.2)),
        det('person', const Rect.fromLTWH(0.4, 0.2, 0.1, 0.5), 0.2),
      ]);
      expect(out, isEmpty);
    });

    test('bearing follows the box, distance follows its height', () {
      final near = projector
          .project([det('person', const Rect.fromLTWH(0.45, 0.2, 0.1, 0.5))])
          .single
          .observation;
      final far = projector
          .project([det('person', const Rect.fromLTWH(0.80, 0.45, 0.02, 0.1))])
          .single
          .observation;
      expect(near.bearingDeg.abs(), lessThan(1));
      expect(far.bearingDeg, greaterThan(40));
      expect(far.distanceM, greaterThan(near.distanceM * 3));
      expect(near.distanceIsEstimate, isTrue);
      expect(near.kind, HazardKind.person);
    });

    test('a wide object covering straight ahead is ahead', () {
      final bus = projector
          .project([det('bus', const Rect.fromLTWH(0.45, 0.3, 0.40, 0.40))])
          .single
          .observation;
      expect(bus.bearingDeg, 0);
      final right = projector
          .project([det('bus', const Rect.fromLTWH(0.60, 0.3, 0.30, 0.40))])
          .single
          .observation;
      expect(right.bearingDeg, closeTo(15, 0.01));
    });

    test('an object cut off by the frame is assumed nearer, not farther', () {
      final whole = projector
          .project([det('car', const Rect.fromLTWH(0.3, 0.3, 0.3, 0.3))])
          .single
          .observation;
      final clipped = projector
          .project([det('car', const Rect.fromLTWH(0.3, 0.7, 0.3, 0.3))])
          .single
          .observation;
      expect(clipped.distanceM, lessThan(whole.distanceM));
    });

    Observation tof(double bearing, double d) => Observation(
      kind: HazardKind.obstacle,
      bearingDeg: bearing,
      distanceM: d,
      source: HazardSource.tof,
      label: 'obstacle',
    );

    test('fusion gives the camera\'s name the ToF\'s distance', () {
      final cam = projector.project([
        det('person', const Rect.fromLTWH(0.44, 0.1, 0.12, 0.7)),
      ]);
      final fused = fuse([tof(2, 1.4), tof(40, 1.0)], cam);
      final person = fused.singleWhere((o) => o.kind == HazardKind.person);
      expect(person.source, HazardSource.fused);
      expect(person.distanceM, 1.4);
      expect(person.distanceIsEstimate, isFalse);
      expect(fused.where((o) => o.kind == HazardKind.obstacle), hasLength(1));
    });

    test('fusion does not explain a near return with a far object', () {
      final cam = projector.project([
        det('car', const Rect.fromLTWH(0.47, 0.46, 0.06, 0.08)),
      ]);
      expect(cam.single.observation.distanceM, greaterThan(8));
      final fused = fuse([tof(0, 0.8)], cam);
      expect(fused, hasLength(2));
      expect(
        fused.singleWhere((o) => o.kind == HazardKind.obstacle).distanceM,
        0.8,
      );
    });

    test('overhead and drop-off returns are never renamed by the camera', () {
      final cam = projector.project([
        det('person', const Rect.fromLTWH(0.44, 0.1, 0.12, 0.7)),
      ]);
      final fused = fuse([
        const Observation(
          kind: HazardKind.dropOff,
          bearingDeg: 0,
          distanceM: 1.5,
          source: HazardSource.tof,
          label: 'drop-off',
        ),
      ], cam);
      expect(fused.map((o) => o.kind), contains(HazardKind.dropOff));
    });
  });

  group('FallDetector', () {
    ImuSample imu({double g = 1, double gyro = 1}) => ImuSample(
      seq: 0,
      pitchDeg: 0,
      rollDeg: 0,
      headingDeg: 0,
      accelG: (0, 0, g),
      gyroDps: gyro,
    );
    Duration ms(int v) => Duration(milliseconds: v);

    test('a knock followed by stillness is a possible fall', () {
      final f = FallDetector();
      expect(f.add(imu(g: 3.6, gyro: 200), ms(0)), isNull);
      FallSignal? signal;
      for (var t = 40; t <= 9000 && signal == null; t += 40) {
        signal = f.add(imu(), ms(t));
      }
      expect(signal, FallSignal.possibleFall);
      expect(f.isDown, isTrue);
    });

    test('ordinary walking never triggers', () {
      final f = FallDetector();
      for (var t = 0; t < 60000; t += 40) {
        final tap = t % 600 == 0 ? 2.2 : 1.0;
        expect(f.add(imu(g: tap, gyro: 60), ms(t)), isNull);
      }
    });

    test('a knock while still walking is forgotten', () {
      final f = FallDetector();
      f.add(imu(g: 3.6, gyro: 200), ms(0));
      for (var t = 40; t < 5000; t += 40) {
        expect(f.add(imu(gyro: 60), ms(t)), isNull);
      }
      for (var t = 5000; t < 20000; t += 40) {
        expect(f.add(imu(), ms(t)), isNull);
      }
    });

    test('standing still without a knock never triggers', () {
      final f = FallDetector();
      for (var t = 0; t < 30000; t += 40) {
        expect(f.add(imu(), ms(t)), isNull);
      }
    });

    test('a gap in the data is not counted as lying still', () {
      final f = FallDetector();
      f.add(imu(g: 3.6), ms(0));
      expect(f.add(imu(), ms(40)), isNull);
      expect(f.add(imu(), ms(8200)), isNull);
      expect(f.isDown, isFalse);
    });

    test('stillness that starts long after the knock does not count', () {
      final f = FallDetector();
      f.add(imu(g: 3.6), ms(0));
      for (var t = 4000; t < 16000; t += 40) {
        expect(f.add(imu(), ms(t)), isNull);
      }
    });

    test('picking the cane up reports recovery', () {
      final f = FallDetector();
      f.add(imu(g: 3.6), ms(0));
      for (var t = 40; t <= 8100; t += 40) {
        f.add(imu(), ms(t));
      }
      expect(f.isDown, isTrue);
      expect(f.add(imu(gyro: 90), ms(8200)), isNull);
      expect(f.add(imu(), ms(8240)), isNull);
      FallSignal? signal;
      for (var t = 8300; t <= 9000 && signal == null; t += 40) {
        signal = f.add(imu(gyro: 90), ms(t));
      }
      expect(signal, FallSignal.recovered);
      expect(f.isDown, isFalse);
    });
  });
}

double _sin(double x) {
  x = x % (2 * 3.14159265);
  var term = x, sum = x;
  for (var n = 1; n < 12; n++) {
    term *= -x * x / ((2 * n) * (2 * n + 1));
    sum += term;
  }
  return sum;
}
