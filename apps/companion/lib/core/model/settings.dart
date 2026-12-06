import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'hazard.dart';

enum AppLanguage {
  en,
  ko;

  String get code => name;
  String get speechLocale => this == ko ? 'ko-KR' : 'en-US';
}

enum VisionModel {
  sidewalk('Sidewalk D0', 'smart_cane_effdet_d0_dist_fp16.tflite'),
  indoor('Indoor D0', 'smart_cane_indoor_effdet_d0_fp16.tflite');

  const VisionModel(this.label, this.filename);
  final String label, filename;
  int get inputSize => 512;

  double get minScore => 0.35;
}

enum Verbosity { minimal, standard, detailed }

enum HapticStrength { low, medium, high }

enum DistanceUnit { meters, feet }

enum ThemeChoice { system, dark, light }

@immutable
class CaneSettings {
  const CaneSettings({
    this.alertRangeM = 2.5,
    this.cameraRingM = 1.0,
    this.tofRingM = 0.5,
    this.speechEnabled = true,
    this.verbosity = Verbosity.standard,
    this.speechRate = 0.55,
    this.hapticStrength = HapticStrength.medium,
    this.phoneVibration = true,
    this.unit = DistanceUnit.meters,
    this.theme = ThemeChoice.system,
    this.language = AppLanguage.en,
    this.mutedKinds = const {},
    this.fallDetection = true,
    this.emergencyCountdownS = 30,
    this.emergencyContactName = '',
    this.emergencyContactPhone = '',
    this.onboarded = false,
    this.demoMode = true,
    this.lookAhead = true,
    this.visionModel = VisionModel.sidewalk,
    this.sweepCalibration,
  });

  final double alertRangeM;

  final double cameraRingM;
  final double tofRingM;

  static const cameraRingRange = (min: 0.5, max: 3.0, step: 0.25);
  static const tofRingRange = (min: 0.2, max: 1.5, step: 0.1);

  final bool speechEnabled;
  final Verbosity verbosity;

  final double speechRate;
  final HapticStrength hapticStrength;

  final bool phoneVibration;
  final DistanceUnit unit;
  final ThemeChoice theme;
  final AppLanguage language;

  final Set<HazardKind> mutedKinds;
  final bool fallDetection;
  final int emergencyCountdownS;
  final String emergencyContactName;
  final String emergencyContactPhone;

  final bool onboarded;

  final bool demoMode;

  final bool lookAhead;
  final VisionModel visionModel;

  final SweepCalibration? sweepCalibration;

  static const _keep = Object();

  static const mutableKinds = [
    HazardKind.person,
    HazardKind.vehicle,
    HazardKind.cyclist,
    HazardKind.animal,
    HazardKind.seating,
    HazardKind.streetFixture,
  ];

  bool get hasEmergencyContact => emergencyContactPhone.trim().isNotEmpty;

  CaneSettings copyWith({
    double? alertRangeM,
    double? cameraRingM,
    double? tofRingM,
    bool? speechEnabled,
    Verbosity? verbosity,
    double? speechRate,
    HapticStrength? hapticStrength,
    bool? phoneVibration,
    DistanceUnit? unit,
    ThemeChoice? theme,
    AppLanguage? language,
    Set<HazardKind>? mutedKinds,
    bool? fallDetection,
    int? emergencyCountdownS,
    String? emergencyContactName,
    String? emergencyContactPhone,
    bool? onboarded,
    bool? demoMode,
    bool? lookAhead,
    VisionModel? visionModel,
    Object? sweepCalibration = _keep,
  }) => CaneSettings(
    alertRangeM: alertRangeM ?? this.alertRangeM,
    cameraRingM: cameraRingM ?? this.cameraRingM,
    tofRingM: tofRingM ?? this.tofRingM,
    speechEnabled: speechEnabled ?? this.speechEnabled,
    verbosity: verbosity ?? this.verbosity,
    speechRate: speechRate ?? this.speechRate,
    hapticStrength: hapticStrength ?? this.hapticStrength,
    phoneVibration: phoneVibration ?? this.phoneVibration,
    unit: unit ?? this.unit,
    theme: theme ?? this.theme,
    language: language ?? this.language,
    mutedKinds: mutedKinds ?? this.mutedKinds,
    fallDetection: fallDetection ?? this.fallDetection,
    emergencyCountdownS: emergencyCountdownS ?? this.emergencyCountdownS,
    emergencyContactName: emergencyContactName ?? this.emergencyContactName,
    emergencyContactPhone: emergencyContactPhone ?? this.emergencyContactPhone,
    onboarded: onboarded ?? this.onboarded,
    demoMode: demoMode ?? this.demoMode,
    lookAhead: lookAhead ?? this.lookAhead,
    visionModel: visionModel ?? this.visionModel,
    sweepCalibration: identical(sweepCalibration, _keep)
        ? this.sweepCalibration
        : sweepCalibration as SweepCalibration?,
  );

  Map<String, Object?> toJson() => {
    'alertRangeM': alertRangeM,
    'cameraRingM': cameraRingM,
    'tofRingM': tofRingM,
    'speechEnabled': speechEnabled,
    'verbosity': verbosity.name,
    'speechRate': speechRate,
    'hapticStrength': hapticStrength.name,
    'phoneVibration': phoneVibration,
    'unit': unit.name,
    'theme': theme.name,
    'language': language.code,
    'mutedKinds': [for (final k in mutedKinds) k.name],
    'fallDetection': fallDetection,
    'emergencyCountdownS': emergencyCountdownS,
    'emergencyContactName': emergencyContactName,
    'emergencyContactPhone': emergencyContactPhone,
    'onboarded': onboarded,
    'demoMode': demoMode,
    'lookAhead': lookAhead,
    'visionModel': visionModel.name,
    'sweepCalibration': sweepCalibration?.toJson(),
  };

  factory CaneSettings.fromJson(Map<String, Object?> json) {
    const d = CaneSettings();
    T pick<T extends Enum>(List<T> values, Object? name, T fallback) =>
        values.where((v) => v.name == name).firstOrNull ?? fallback;
    double num_(Object? v, double fallback, double lo, double hi) =>
        v is num && v.isFinite ? v.toDouble().clamp(lo, hi) : fallback;
    final muted = json['mutedKinds'];
    return CaneSettings(
      alertRangeM: num_(json['alertRangeM'], d.alertRangeM, 1, 4),
      cameraRingM: num_(
        json['cameraRingM'],
        d.cameraRingM,
        cameraRingRange.min,
        cameraRingRange.max,
      ),
      tofRingM: num_(
        json['tofRingM'],
        d.tofRingM,
        tofRingRange.min,
        tofRingRange.max,
      ),
      speechEnabled: json['speechEnabled'] as bool? ?? d.speechEnabled,
      verbosity: pick(Verbosity.values, json['verbosity'], d.verbosity),
      speechRate: num_(json['speechRate'], d.speechRate, 0.2, 1),
      hapticStrength: pick(
        HapticStrength.values,
        json['hapticStrength'],
        d.hapticStrength,
      ),
      phoneVibration: json['phoneVibration'] as bool? ?? d.phoneVibration,
      unit: pick(DistanceUnit.values, json['unit'], d.unit),
      theme: pick(ThemeChoice.values, json['theme'], d.theme),
      language: pick(AppLanguage.values, json['language'], d.language),
      mutedKinds: {
        if (muted is List)
          for (final name in muted)
            ...mutableKinds.where((k) => k.name == name),
      },
      fallDetection: json['fallDetection'] as bool? ?? d.fallDetection,
      emergencyCountdownS: num_(
        json['emergencyCountdownS'],
        d.emergencyCountdownS.toDouble(),
        10,
        120,
      ).round(),
      emergencyContactName:
          json['emergencyContactName'] as String? ?? d.emergencyContactName,
      emergencyContactPhone:
          json['emergencyContactPhone'] as String? ?? d.emergencyContactPhone,
      onboarded: json['onboarded'] as bool? ?? d.onboarded,
      demoMode: json['demoMode'] as bool? ?? d.demoMode,
      lookAhead: json['lookAhead'] as bool? ?? d.lookAhead,
      visionModel: pick(VisionModel.values, json['visionModel'], d.visionModel),
      sweepCalibration: SweepCalibration.fromJson(json['sweepCalibration']),
    );
  }
}

class SweepCalibration {
  const SweepCalibration({required this.usualDeg, required this.wideDeg});
  final double usualDeg, wideDeg;

  double get wideRatio =>
      math.sqrt(wideDeg / usualDeg).clamp(1.25, 2.0).toDouble();

  Map<String, double> toJson() => {'usualDeg': usualDeg, 'wideDeg': wideDeg};

  static SweepCalibration? fromJson(Object? json) {
    if (json is! Map) return null;
    final usual = json['usualDeg'], wide = json['wideDeg'];
    if (usual is! num || wide is! num || !usual.isFinite || !wide.isFinite) {
      return null;
    }
    if (usual < 10 || usual > 120 || wide <= usual) return null;
    return SweepCalibration(
      usualDeg: usual.toDouble(),
      wideDeg: wide.toDouble(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SweepCalibration &&
      other.usualDeg == usualDeg &&
      other.wideDeg == wideDeg;

  @override
  int get hashCode => Object.hash(usualDeg, wideDeg);
}
