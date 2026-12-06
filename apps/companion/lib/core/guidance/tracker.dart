import 'dart:math' as math;

import '../model/hazard.dart';
import '../perception/geometry.dart';

class TrackedObject {
  TrackedObject._({
    required this.id,
    required this.kind,
    required this.label,
    required this.source,
    required this.bearingDeg,
    required this.distanceM,
    required this.zone,
    required this.distanceIsEstimate,
    required this.firstSeen,
    required this.confidence,
  }) : lastSeen = firstSeen,
       _measuredAt = firstSeen,
       _kindSeen = firstSeen,
       _closingSince = firstSeen;

  final int id;
  HazardKind kind;
  String label;
  HazardSource source;
  double bearingDeg;
  double distanceM;
  Zone zone;
  bool distanceIsEstimate;
  double confidence;

  bool atNearLimit = false;

  bool coasting = false;
  final Duration firstSeen;
  Duration lastSeen;

  double closingSpeedMps = 0;
  int hits = 1;

  Duration _kindSeen;

  Duration _measuredAt;

  Duration _closingSince;

  double get lateralM => distanceM * math.sin(radians(bearingDeg));
  double get forwardM => distanceM * math.cos(radians(bearingDeg));

  Duration speedAge(Duration now) => now - _closingSince;
}

class HazardTracker {
  HazardTracker({this.geometry = const CaneGeometry()});

  final CaneGeometry geometry;

  static const _sectorHalfDeg = 12.0;

  final _tracks = <TrackedObject>[];
  int _nextId = 1;

  void update(Duration now, List<Observation> observations) {
    final unmatched = [..._tracks];
    final sorted = [...observations]
      ..sort((a, b) => a.distanceM.compareTo(b.distanceM));

    for (final o in sorted) {
      TrackedObject? best;
      var bestCost = double.infinity;
      for (final t in unmatched) {
        final cost = _cost(t, o);
        if (cost != null && cost < bestCost) {
          best = t;
          bestCost = cost;
        }
      }
      if (best == null) {
        _tracks.add(_spawn(o, now));
      } else {
        unmatched.remove(best);
        _absorb(best, o, now);
      }
    }
    prune(now);
  }

  void prune(Duration now) {
    final dt = _prunedAt == null
        ? 0.0
        : ((now - _prunedAt!).inMicroseconds / 1e6).clamp(0.0, 0.5);
    _prunedAt = now;

    _tracks.removeWhere((t) {
      final unseen = now - t.lastSeen;
      if (_coasts(t.kind) && t.hits >= 2) {
        if (unseen > const Duration(milliseconds: 250)) {
          t.coasting = true;
          t.distanceM -= t.closingSpeedMps.clamp(0.0, 2.0) * dt;
        }
        return unseen > _coastFor || t.distanceM < 0.15;
      }
      final hold = t.distanceIsEstimate
          ? const Duration(milliseconds: 900)
          : const Duration(milliseconds: 450);
      return unseen > hold;
    });

    _tracks.removeWhere(
      (rough) =>
          rough.distanceIsEstimate &&
          _tracks.any(
            (exact) =>
                !exact.distanceIsEstimate &&
                exact.kind == rough.kind &&
                wrapDeg(exact.bearingDeg - rough.bearingDeg).abs() < 14 &&
                exact.distanceM < rough.distanceM * 1.5 + 0.5,
          ),
    );

    for (final t in _tracks) {
      if (_isNamed(t.kind) &&
          now - t._kindSeen > const Duration(milliseconds: 1500)) {
        t.kind = HazardKind.obstacle;
        t.label = 'obstacle';
        t.source = HazardSource.tof;
      }
    }
  }

  static const _coastFor = Duration(milliseconds: 2500);

  static const _measuredFor = Duration(milliseconds: 450);
  Duration? _prunedAt;

  static bool _coasts(HazardKind k) =>
      k == HazardKind.overhead || k == HazardKind.dropOff;

  void clearDropOffs() =>
      _tracks.removeWhere((t) => t.kind == HazardKind.dropOff);

  bool get tracksDropOff => _tracks.any((t) => t.kind == HazardKind.dropOff);

  List<TrackedObject> confirmed() => [
    for (final t in _tracks)
      if (t.hits >= 2 ||
          t.confidence >= 0.75 && t.source != HazardSource.tof ||
          // Close ToF observations already require agreement between zones.
          !t.distanceIsEstimate &&
              t.kind != HazardKind.dropOff &&
              t.distanceM < 1.0)
        t,
  ];

  void clear() => _tracks.clear();

  void forget(bool Function(TrackedObject track) test) =>
      _tracks.removeWhere(test);

  static bool _isNamed(HazardKind k) =>
      k != HazardKind.obstacle &&
      k != HazardKind.overhead &&
      k != HazardKind.dropOff;

  double? _cost(TrackedObject t, Observation o) {
    final sameKind = t.kind == o.kind;
    final upgrade =
        t.kind == HazardKind.obstacle && _isNamed(o.kind) ||
        o.kind == HazardKind.obstacle && _isNamed(t.kind);
    if (!sameKind && !upgrade) return null;

    if (o.kind == HazardKind.dropOff) {
      final gap = (t.distanceM - o.distanceM).abs();
      return gap < 1.0 ? gap : null;
    }

    if (t.distanceIsEstimate || o.distanceIsEstimate) {
      final bearingGap = wrapDeg(t.bearingDeg - o.bearingDeg).abs();
      final ratio = o.distanceM / t.distanceM;
      if (bearingGap > 14 || ratio < 0.4 || ratio > 2.5) return null;
      return bearingGap / 14 + (ratio > 1 ? ratio - 1 : 1 / ratio - 1);
    }

    final dx = t.lateralM - o.lateralM;
    final dy = t.forwardM - o.forwardM;
    final gap = math.sqrt(dx * dx + dy * dy);
    final gate = math.max(0.6, 0.3 * t.distanceM);
    return gap < gate ? gap / gate : null;
  }

  TrackedObject _spawn(Observation o, Duration now) => TrackedObject._(
    id: _nextId++,
    kind: o.kind,
    label: o.label,
    source: o.source,
    bearingDeg: o.bearingDeg,
    distanceM: o.distanceM,
    zone: _zoneFor(o.bearingDeg, o.distanceM, o.distanceIsEstimate, null),
    distanceIsEstimate: o.distanceIsEstimate,
    firstSeen: now,
    confidence: o.confidence,
  )..atNearLimit = o.atNearLimit;

  void _absorb(TrackedObject t, Observation o, Duration now) {
    final dt = (now - t.lastSeen).inMicroseconds / 1e6;
    t.hits++;
    t.lastSeen = now;
    t.coasting = false;
    t.atNearLimit = o.atNearLimit;
    t.confidence = math.max(t.confidence * 0.9, o.confidence);

    if (_isNamed(o.kind)) {
      t.kind = o.kind;
      t.label = o.label;
      t._kindSeen = now;
    }

    if (!o.distanceIsEstimate) t._measuredAt = now;

    if (o.distanceIsEstimate &&
        !t.distanceIsEstimate &&
        now - t._measuredAt <= _measuredFor) {
      return;
    }

    if (t.distanceIsEstimate != o.distanceIsEstimate) {
      t.distanceIsEstimate = o.distanceIsEstimate;
      t.distanceM = o.distanceM;
      t.bearingDeg = o.bearingDeg;
      t.closingSpeedMps = 0;
      t._closingSince = now;
    } else {
      const alpha = 0.5;
      final previous = t.distanceM;
      t.distanceM += alpha * (o.distanceM - t.distanceM);
      t.bearingDeg += alpha * wrapDeg(o.bearingDeg - t.bearingDeg);
      if (dt >= 0.03) {
        final raw = ((previous - t.distanceM) / dt).clamp(-15.0, 15.0);
        t.closingSpeedMps += 0.3 * (raw - t.closingSpeedMps);
      }
    }
    t.source = switch ((t.distanceIsEstimate, _isNamed(t.kind))) {
      (true, _) => HazardSource.camera,
      (false, true) => HazardSource.fused,
      (false, false) => HazardSource.tof,
    };
    t.zone = _zoneFor(t.bearingDeg, t.distanceM, t.distanceIsEstimate, t.zone);
  }

  Zone _zoneFor(
    double bearingDeg,
    double distanceM,
    bool estimate,
    Zone? prev,
  ) {
    final double value;
    final double half;
    final double margin;
    if (estimate) {
      value = bearingDeg;
      half = _sectorHalfDeg;
      margin = 3;
    } else {
      value = distanceM * math.sin(radians(bearingDeg));
      half = geometry.corridorHalfWidthM;
      margin = 0.08;
    }
    switch (prev) {
      case null:
        return value < -half
            ? Zone.left
            : value > half
            ? Zone.right
            : Zone.center;
      case Zone.center:
        if (value < -(half + margin)) return Zone.left;
        if (value > half + margin) return Zone.right;
        return Zone.center;
      case Zone.left:
        if (value > half + margin) return Zone.right;
        if (value > -(half - margin)) return Zone.center;
        return Zone.left;
      case Zone.right:
        if (value < -(half + margin)) return Zone.left;
        if (value < half - margin) return Zone.center;
        return Zone.right;
    }
  }
}
