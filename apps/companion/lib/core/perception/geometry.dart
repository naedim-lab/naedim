import 'dart:math' as math;

import '../model/hazard.dart';

const _deg = math.pi / 180;

double radians(double deg) => deg * _deg;
double degrees(double rad) => rad / _deg;

double wrapDeg(double deg) {
  var a = deg % 360;
  if (a > 180) a -= 360;
  return a;
}

typedef Vec3 = ({double x, double y, double z});

/// Sensor angles are positive right and up. Yaw is relative to the walker's direction of travel.
Vec3 rayDirection({
  required double azimuthDeg,
  required double elevationDeg,
  double pitchDeg = 0,
  double rollDeg = 0,
  double yawDeg = 0,
}) {
  final az = radians(azimuthDeg);
  final el = radians(elevationDeg);
  var x = math.sin(az) * math.cos(el);
  var y = math.cos(az) * math.cos(el);
  var z = math.sin(el);

  final r = radians(rollDeg);
  final xr = x * math.cos(r) + z * math.sin(r);
  final zr = -x * math.sin(r) + z * math.cos(r);
  x = xr;
  z = zr;

  final p = radians(pitchDeg);
  final yp = y * math.cos(p) - z * math.sin(p);
  final zp = y * math.sin(p) + z * math.cos(p);
  y = yp;
  z = zp;

  final w = radians(yawDeg);
  final xw = x * math.cos(w) + y * math.sin(w);
  final yw = -x * math.sin(w) + y * math.cos(w);
  return (x: xw, y: yw, z: z);
}

class CaneGeometry {
  const CaneGeometry({
    this.sensorHeightM = 0.85,
    this.mountPitchDeg = -8,
    this.tofHFovDeg = 60,
    this.tofVFovDeg = 60,
    this.tofMaxRangeM = 3.5,
    this.cameraHFovDeg = 150,
    this.cameraVFovDeg = 110,
    this.corridorHalfWidthM = 0.35,
    this.walkerHeightM = 1.75,
    this.minObstacleHeightM = 0.10,
  });

  static const caneTip = CaneGeometry(
    sensorHeightM: 0.05,
    mountPitchDeg: 10,
    tofHFovDeg: 25,
    tofVFovDeg: 25,
    tofMaxRangeM: 1.0,
    minObstacleHeightM: 0.02,
  );

  final double sensorHeightM;

  final double mountPitchDeg;
  final double tofHFovDeg;
  final double tofVFovDeg;
  final double tofMaxRangeM;
  final double cameraHFovDeg;
  final double cameraVFovDeg;

  final double corridorHalfWidthM;
  final double walkerHeightM;

  final double minObstacleHeightM;

  CaneGeometry withCameraFov(double h, double v) => CaneGeometry(
    sensorHeightM: sensorHeightM,
    mountPitchDeg: mountPitchDeg,
    tofHFovDeg: tofHFovDeg,
    tofVFovDeg: tofVFovDeg,
    tofMaxRangeM: tofMaxRangeM,
    cameraHFovDeg: h,
    cameraVFovDeg: v,
    corridorHalfWidthM: corridorHalfWidthM,
    walkerHeightM: walkerHeightM,
    minObstacleHeightM: minObstacleHeightM,
  );

  Zone zoneForLateral(double xM) {
    if (xM < -corridorHalfWidthM) return Zone.left;
    if (xM > corridorHalfWidthM) return Zone.right;
    return Zone.center;
  }
}

class SweepTracker {
  static const _timeConstantS = 1.5;

  double? _bodyHeadingDeg;
  Duration? _last;

  double offsetDeg = 0;

  double? get bodyHeadingDeg => _bodyHeadingDeg;

  void update(double headingDeg, Duration now) {
    final body = _bodyHeadingDeg;
    final last = _last;
    _last = now;
    if (body == null || last == null) {
      _bodyHeadingDeg = headingDeg;
      offsetDeg = 0;
      return;
    }
    final dt = (now - last).inMicroseconds / 1e6;
    if (dt <= 0) return;
    if (dt > 2) {
      _bodyHeadingDeg = headingDeg;
      offsetDeg = 0;
      return;
    }
    final alpha = 1 - math.exp(-dt / _timeConstantS);
    final next = body + alpha * wrapDeg(headingDeg - body);
    _bodyHeadingDeg = next % 360;
    offsetDeg = wrapDeg(headingDeg - next);
  }

  void reset() {
    _bodyHeadingDeg = null;
    _last = null;
    offsetDeg = 0;
  }
}
