import 'dart:math' as math;

import 'package:flutter/foundation.dart';

enum Zone { left, center, right }

enum HazardKind {
  obstacle,

  overhead,

  dropOff,
  person,
  vehicle,
  cyclist,
  animal,
  seating,
  streetFixture,
}

enum HazardSource { tof, camera, fused }

enum Severity implements Comparable<Severity> {
  info,
  caution,
  warning,
  danger;

  bool operator >=(Severity other) => index >= other.index;
  bool operator >(Severity other) => index > other.index;
  bool operator <(Severity other) => index < other.index;
  bool operator <=(Severity other) => index <= other.index;

  @override
  int compareTo(Severity other) => index.compareTo(other.index);
}

@immutable
class Observation {
  const Observation({
    required this.kind,
    required this.bearingDeg,
    required this.distanceM,
    required this.source,
    required this.label,
    this.confidence = 1,
    this.distanceIsEstimate = false,
    this.atNearLimit = false,
  });

  final HazardKind kind;

  final double bearingDeg;
  final double distanceM;
  final HazardSource source;

  final String label;
  final double confidence;

  final bool distanceIsEstimate;

  final bool atNearLimit;

  double get lateralM => distanceM * math.sin(bearingDeg * math.pi / 180);

  double get forwardM => distanceM * math.cos(bearingDeg * math.pi / 180);

  Observation copyWith({
    HazardKind? kind,
    double? bearingDeg,
    double? distanceM,
    HazardSource? source,
    String? label,
    double? confidence,
    bool? distanceIsEstimate,
    bool? atNearLimit,
  }) => Observation(
    kind: kind ?? this.kind,
    bearingDeg: bearingDeg ?? this.bearingDeg,
    distanceM: distanceM ?? this.distanceM,
    source: source ?? this.source,
    label: label ?? this.label,
    confidence: confidence ?? this.confidence,
    distanceIsEstimate: distanceIsEstimate ?? this.distanceIsEstimate,
    atNearLimit: atNearLimit ?? this.atNearLimit,
  );

  @override
  String toString() =>
      'Observation($label ${bearingDeg.toStringAsFixed(0)}deg '
      '${distanceM.toStringAsFixed(2)}m ${source.name})';
}

@immutable
class Hazard {
  const Hazard({
    required this.id,
    required this.kind,
    required this.zone,
    required this.bearingDeg,
    required this.distanceM,
    required this.closingSpeedMps,
    required this.severity,
    required this.source,
    required this.label,
    required this.distanceIsEstimate,
    required this.firstSeen,
  });

  final int id;
  final HazardKind kind;
  final Zone zone;
  final double bearingDeg;
  final double distanceM;

  final double closingSpeedMps;
  final Severity severity;
  final HazardSource source;
  final String label;
  final bool distanceIsEstimate;
  final Duration firstSeen;

  @override
  String toString() =>
      'Hazard(#$id $label ${zone.name} ${distanceM.toStringAsFixed(2)}m ${severity.name})';
}
