import 'dart:math' as math;

class SimObject {
  SimObject({
    required this.name,
    required this.x,
    required this.y,
    required this.radius,
    this.cameraLabel,
    this.zMin = 0,
    this.zMax = 1.7,
    this.vx = 0,
    this.vy = 0,
    this.wakeAtY,
  });

  final String name;

  final String? cameraLabel;

  double x;
  double y;
  final double radius;
  final double zMin;
  final double zMax;
  final double vx;
  final double vy;

  final double? wakeAtY;

  bool get moves => vx != 0 || vy != 0;

  SimObject clone() => SimObject(
    name: name,
    cameraLabel: cameraLabel,
    x: x,
    y: y,
    radius: radius,
    zMin: zMin,
    zMax: zMax,
    vx: vx,
    vy: vy,
    wakeAtY: wakeAtY,
  );
}

class SimDropOff {
  const SimDropOff({required this.y0, required this.y1, this.depth = 0.6});
  final double y0;
  final double y1;
  final double depth;
}

class SimScenario {
  const SimScenario({
    required this.id,
    required this.length,
    required this.objects,
    this.dropOffs = const [],
  });

  final String id;
  final double length;
  final List<SimObject> Function() objects;
  final List<SimDropOff> dropOffs;

  static final cityWalk = SimScenario(
    id: 'city',
    length: 62,
    dropOffs: const [SimDropOff(y0: 58, y1: 70)],
    objects: () => [
      SimObject(name: 'pole', x: 0.05, y: 7, radius: 0.08, zMax: 2.5),
      SimObject(
        name: 'oncoming person',
        cameraLabel: 'person',
        x: 0.95,
        y: 26,
        radius: 0.25,
        vy: -1.1,
        wakeAtY: 8,
      ),
      SimObject(
        name: 'parked car',
        cameraLabel: 'car',
        x: 2.6,
        y: 21,
        radius: 0.95,
        zMax: 1.5,
      ),
      SimObject(
        name: 'branch',
        x: 0,
        y: 27,
        radius: 0.5,
        zMin: 1.35,
        zMax: 1.9,
      ),
      SimObject(
        name: 'cyclist',
        cameraLabel: 'bicycle',
        x: -1.3,
        y: 58,
        radius: 0.35,
        zMax: 1.6,
        vy: -4.5,
        wakeAtY: 29,
      ),
      SimObject(
        name: 'bench',
        cameraLabel: 'bench',
        x: 1.05,
        y: 41,
        radius: 0.45,
        zMax: 0.9,
      ),
      SimObject(
        name: 'crossing person',
        cameraLabel: 'person',
        x: -3.2,
        y: 49,
        radius: 0.25,
        vx: 0.9,
        wakeAtY: 44.2,
      ),
    ],
  );

  static final openPath = SimScenario(
    id: 'open',
    length: 40,
    objects: () => [
      SimObject(
        name: 'bench',
        cameraLabel: 'bench',
        x: 1.6,
        y: 18,
        radius: 0.45,
        zMax: 0.9,
      ),
      SimObject(
        name: 'person',
        cameraLabel: 'person',
        x: -1.5,
        y: 45,
        radius: 0.25,
        vy: -1.2,
        wakeAtY: 20,
      ),
    ],
  );

  static final crossing = SimScenario(
    id: 'crossing',
    length: 36,
    objects: () => [
      SimObject(
        name: 'car',
        cameraLabel: 'car',
        x: -9,
        y: 9,
        radius: 0.95,
        zMax: 1.5,
        vx: 5,
        wakeAtY: 3.5,
      ),
      SimObject(
        name: 'person',
        cameraLabel: 'person',
        x: 0.2,
        y: 13,
        radius: 0.25,
      ),
      SimObject(
        name: 'bus',
        cameraLabel: 'bus',
        x: 12,
        y: 22,
        radius: 1.4,
        zMax: 3,
        vx: -4,
        wakeAtY: 14,
      ),
      SimObject(
        name: 'dog',
        cameraLabel: 'dog',
        x: -2.5,
        y: 29,
        radius: 0.2,
        zMax: 0.6,
        vx: 1.2,
        wakeAtY: 25.5,
      ),
    ],
  );

  static final all = [cityWalk, crossing, openPath];
}

class SimWorld {
  SimWorld(this.scenario) {
    reset();
  }

  final SimScenario scenario;

  double walkerX = 0;
  double walkerY = 0;
  double walkerSpeed = 0;
  bool caneDropped = false;
  late List<SimObject> objects;
  double _waitedAtEdge = 0;

  static const cruiseSpeed = 1.25;

  void reset() {
    walkerX = 0;
    walkerY = 0;
    walkerSpeed = 0;
    _waitedAtEdge = 0;
    objects = scenario.objects();
  }

  double groundDropAt(double y) {
    for (final d in scenario.dropOffs) {
      if (y >= d.y0 && y <= d.y1) return d.depth;
    }
    return 0;
  }

  void advance(double dt) {
    for (final o in objects) {
      final wake = o.wakeAtY;
      if (o.moves && (wake == null || walkerY >= wake)) {
        o.x += o.vx * dt;
        o.y += o.vy * dt;
      }
    }
    if (caneDropped) {
      walkerSpeed = 0;
      return;
    }

    var targetX = 0.0;
    var targetSpeed = cruiseSpeed;
    for (final o in objects) {
      final dy = o.y - walkerY;
      final dx = o.x - walkerX;
      if (dy < -0.3 || dy > 2.4) continue;
      final clearance = o.radius + 0.45;
      if (dx.abs() >= clearance + 0.25 && !o.moves) continue;
      if (o.moves) {
        if (dx.abs() < clearance + 0.5 && dy > 0 && dy < 1.6) targetSpeed = 0;
        continue;
      }
      if ((o.x).abs() < clearance) {
        targetX = o.x >= 0 ? o.x - clearance - 0.3 : o.x + clearance + 0.3;
      }
      if (dx.abs() < clearance) {
        targetSpeed = dy < 0.9 ? 0 : math.min(targetSpeed, 0.6);
      }
    }
    for (final d in scenario.dropOffs) {
      final gap = d.y0 - walkerY;
      if (gap < 2.2 && gap > 0) {
        targetSpeed = gap < 0.85 ? 0 : math.min(targetSpeed, 0.7);
        if (gap < 0.85) {
          _waitedAtEdge += dt;
          if (_waitedAtEdge > 4) {
            reset();
            return;
          }
        }
      }
    }

    walkerSpeed += (targetSpeed - walkerSpeed).clamp(-3.0 * dt, 1.5 * dt);
    walkerY += walkerSpeed * dt;
    final shift = (targetX - walkerX).clamp(-0.7 * dt, 0.7 * dt);
    walkerX += shift;
    if (walkerY >= scenario.length) reset();
  }

  double? castRay(
    double dx,
    double dy,
    double dz,
    double sensorHeight,
    double maxRange, {
    bool ground = true,
    bool solids = true,
  }) {
    var best = double.infinity;

    if (ground && dz < -1e-6) {
      var t = sensorHeight / -dz;
      final drop = groundDropAt(walkerY + dy * t);
      if (drop > 0) t = (sensorHeight + drop) / -dz;
      best = t;
    }

    final flat = dx * dx + dy * dy;
    if (solids && flat > 1e-9) {
      for (final o in objects) {
        final cx = o.x - walkerX;
        final cy = o.y - walkerY;
        final b = dx * cx + dy * cy;
        final c = cx * cx + cy * cy - o.radius * o.radius;
        final disc = b * b - flat * c;
        if (disc < 0) continue;
        final t = (b - math.sqrt(disc)) / flat;
        if (t <= 0.02 || t >= best) continue;
        final z = sensorHeight + dz * t;
        if (z < o.zMin || z > o.zMax) continue;
        best = t;
      }
    }
    return best <= maxRange ? best : null;
  }
}
