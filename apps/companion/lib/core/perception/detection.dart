import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect;

import '../model/hazard.dart';
import 'geometry.dart';

class Detection {
  const Detection({
    required this.label,
    required this.score,
    required this.box,
    this.modelDistanceM,
  });

  final String label;
  final double score;

  final Rect box;

  final double? modelDistanceM;

  @override
  String toString() => 'Detection($label ${score.toStringAsFixed(2)})';
}

class CameraFrame {
  const CameraFrame({
    required this.seq,
    this.jpeg,
    this.annotations,
    this.ageMs = 0,
  });

  final int seq;

  final int ageMs;

  final Uint8List? jpeg;

  final List<Detection>? annotations;
}

class DetailFrame {
  const DetailFrame({
    required this.id,
    this.jpeg,
    this.annotations,
    this.ageMs = 0,
    this.width = 0,
    this.height = 0,
  });

  final int id;
  final int ageMs;
  final int width, height;
  final Uint8List? jpeg;

  final List<Detection>? annotations;

  bool get refused => jpeg == null && annotations == null;
}

abstract class ObjectDetector {
  Future<List<Detection>> detect(Uint8List jpeg, {Rect? crop});

  Future<void> reset();

  Future<void> dispose();
}

class HazardClass {
  const HazardClass(this.kind, this.heightM);
  final HazardKind kind;

  final double heightM;
}

const hazardClasses = <String, HazardClass>{
  'person': HazardClass(HazardKind.person, 1.7),
  'bicycle': HazardClass(HazardKind.cyclist, 1.1),
  'motorcycle': HazardClass(HazardKind.cyclist, 1.2),
  'car': HazardClass(HazardKind.vehicle, 1.5),
  'bus': HazardClass(HazardKind.vehicle, 3.0),
  'truck': HazardClass(HazardKind.vehicle, 2.8),
  'dog': HazardClass(HazardKind.animal, 0.6),
  'cat': HazardClass(HazardKind.animal, 0.3),
  'bench': HazardClass(HazardKind.seating, 0.9),
  'chair': HazardClass(HazardKind.seating, 0.9),
  'table': HazardClass(HazardKind.seating, 0.75),
  'potted plant': HazardClass(HazardKind.streetFixture, 0.8),
  'fire hydrant': HazardClass(HazardKind.streetFixture, 0.8),
  'parking meter': HazardClass(HazardKind.streetFixture, 1.3),
  'wheelchair': HazardClass(HazardKind.person, 1.3),
  'stroller': HazardClass(HazardKind.streetFixture, 1.0),
  'scooter': HazardClass(HazardKind.cyclist, 1.1),
  'barricade': HazardClass(HazardKind.streetFixture, 1.0),
  'bollard': HazardClass(HazardKind.streetFixture, 0.9),
  'cart': HazardClass(HazardKind.streetFixture, 1.0),
  'kiosk': HazardClass(HazardKind.streetFixture, 2.0),
  'sign board': HazardClass(HazardKind.streetFixture, 1.0),
  'pole': HazardClass(HazardKind.streetFixture, 3.0),
  'utility box': HazardClass(HazardKind.streetFixture, 1.2),
  'bus stop': HazardClass(HazardKind.streetFixture, 2.5),
  'traffic light': HazardClass(HazardKind.streetFixture, 3.0),
  'signal box': HazardClass(HazardKind.streetFixture, 1.5),
  'traffic sign': HazardClass(HazardKind.streetFixture, 2.5),
  'tree': HazardClass(HazardKind.streetFixture, 3.0),
  'sofa': HazardClass(HazardKind.seating, 0.85),
  'bed': HazardClass(HazardKind.seating, 0.6),
  'shelf': HazardClass(HazardKind.streetFixture, 1.5),
  'trash bin': HazardClass(HazardKind.streetFixture, 0.7),
  'box': HazardClass(HazardKind.streetFixture, 0.5),
  'bag': HazardClass(HazardKind.streetFixture, 0.5),
  'door': HazardClass(HazardKind.streetFixture, 2.0),
  'printer': HazardClass(HazardKind.streetFixture, 0.6),
  'whiteboard': HazardClass(HazardKind.streetFixture, 1.8),
};

class CameraSighting {
  const CameraSighting({
    required this.observation,
    required this.minBearingDeg,
    required this.maxBearingDeg,
  });

  final Observation observation;

  final double minBearingDeg;
  final double maxBearingDeg;
}

class CameraProjector {
  const CameraProjector({
    this.geometry = const CaneGeometry(),
    this.minScore = 0.45,
  });

  final CaneGeometry geometry;
  final double minScore;

  double? estimateDistanceM(Detection d) {
    final cls = hazardClasses[d.label];
    if (cls == null) return null;
    final g = geometry;
    final angularHeight = radians(d.box.height * g.cameraVFovDeg);
    if (!angularHeight.isFinite || angularHeight <= 0.01) return null;
    final clipped = d.box.top <= 0.01 || d.box.bottom >= 0.99;
    final apparent = clipped ? angularHeight / 0.6 : angularHeight;
    final sizeGuess = cls.heightM / (2 * math.tan(apparent / 2));
    // The distance head assumes one frame width of focal length. The lens model uses 0.5 / half-FOV in radians.
    final model = d.modelDistanceM;
    return (model != null && model.isFinite && model > 0
            ? model * 0.5 / radians(g.cameraHFovDeg / 2)
            : sizeGuess)
        .clamp(0.3, 40.0);
  }

  List<CameraSighting> project(
    List<Detection> detections, {
    double sweepDeg = 0,
  }) {
    final g = geometry;
    final out = <CameraSighting>[];
    for (final d in detections) {
      final cls = hazardClasses[d.label];
      if (cls == null ||
          !d.score.isFinite ||
          d.score < minScore ||
          d.score > 1) {
        continue;
      }
      final box = d.box;
      if (!sweepDeg.isFinite ||
          ![
            box.left,
            box.top,
            box.right,
            box.bottom,
          ].every((v) => v.isFinite) ||
          box.left < 0 ||
          box.top < 0 ||
          box.right > 1 ||
          box.bottom > 1 ||
          box.width <= 0 ||
          box.height <= 0) {
        continue;
      }
      double bearing(double u) => (u - 0.5) * g.cameraHFovDeg + sweepDeg;

      final distance = estimateDistanceM(d);
      if (distance == null) continue;

      out.add(
        CameraSighting(
          observation: Observation(
            kind: cls.kind,
            bearingDeg: 0.0.clamp(bearing(box.left), bearing(box.right)),
            distanceM: distance,
            source: HazardSource.camera,
            label: d.label,
            confidence: d.score,
            distanceIsEstimate: true,
          ),
          minBearingDeg: bearing(box.left),
          maxBearingDeg: bearing(box.right),
        ),
      );
    }
    return out;
  }
}

List<Observation> fuse(List<Observation> tof, List<CameraSighting> camera) {
  const bearingMarginDeg = 6;
  final remaining = [...tof];
  final out = <Observation>[];

  final sightings = [
    ...camera,
  ]..sort((a, b) => a.observation.distanceM.compareTo(b.observation.distanceM));

  for (final s in sightings) {
    final cam = s.observation;
    final inside = remaining.where(
      (o) =>
          o.kind == HazardKind.obstacle &&
          o.bearingDeg >= s.minBearingDeg - bearingMarginDeg &&
          o.bearingDeg <= s.maxBearingDeg + bearingMarginDeg &&
          o.distanceM <= cam.distanceM * 1.8 + 0.5 &&
          o.distanceM >= cam.distanceM * 0.35 - 0.5,
    );
    if (inside.isEmpty) {
      out.add(cam);
      continue;
    }
    final nearest = inside.reduce((a, b) => a.distanceM <= b.distanceM ? a : b);
    remaining.removeWhere(
      (o) => inside.contains(o) && o.distanceM <= nearest.distanceM + 0.6,
    );
    out.add(
      cam.copyWith(
        bearingDeg: nearest.bearingDeg,
        distanceM: nearest.distanceM,
        source: HazardSource.fused,
        distanceIsEstimate: false,
      ),
    );
  }
  return [...remaining, ...out];
}
