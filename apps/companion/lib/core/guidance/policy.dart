import 'dart:math' as math;

import '../model/hazard.dart';
import '../model/settings.dart';
import '../protocol/haptic_command.dart';
import 'tracker.dart';

class AlertPolicy {
  const AlertPolicy();

  static const _minSpeedAge = Duration(milliseconds: 400);

  static const _tofDangerM = 1.5;
  static const _warningM = 2.0;

  Severity assess(TrackedObject t, CaneSettings s, Duration now) {
    final range = s.alertRangeM;
    final d = t.distanceM;
    final center = t.zone == Zone.center;

    if (t.kind == HazardKind.dropOff) {
      if (t.atNearLimit || d <= math.max(1.0, 0.45 * range)) {
        return Severity.danger;
      }
      if (d <= range * 1.2) return Severity.warning;
      return Severity.caution;
    }

    final reach = switch (t.kind) {
      HazardKind.vehicle => math.min(range * 2.5, 10.0),
      HazardKind.cyclist => range * 2,
      _ => range,
    };

    Severity severity;
    if (center) {
      if (!t.distanceIsEstimate && d <= _tofDangerM) {
        severity = Severity.danger;
      } else if (d <= _warningM) {
        severity = Severity.warning;
      } else if (d <= reach) {
        severity = Severity.caution;
      } else {
        severity = Severity.info;
      }
      if (t.kind == HazardKind.overhead && severity == Severity.caution) {
        severity = Severity.warning;
      }
    } else {
      severity = d <= 0.6 * range ? Severity.caution : Severity.info;
    }

    final closing = t.closingSpeedMps;
    final miss = t.lateralM.abs();
    if (closing >= 0.5 && t.speedAge(now) >= _minSpeedAge && miss < 1.3) {
      final ttc = d / closing;
      final fast = t.kind == HazardKind.vehicle || t.kind == HazardKind.cyclist;
      final onCourse = center && miss < 0.8;
      Severity byTime = Severity.info;
      if (fast) {
        if (ttc < 2.0) {
          byTime = onCourse ? Severity.danger : Severity.warning;
        } else if (ttc < 4.0) {
          byTime = onCourse ? Severity.warning : Severity.caution;
        }
      } else if (onCourse && d <= reach) {
        if (ttc < 1.2) {
          byTime = Severity.danger;
        } else if (ttc < 2.5) {
          byTime = Severity.warning;
        }
      }
      if (byTime > severity) severity = byTime;
    } else if (closing <= -0.4 &&
        t.kind == HazardKind.person &&
        severity == Severity.caution) {
      severity = Severity.info;
    }
    // Camera-only closing speed also comes from estimated range, so it can only warn.
    if (t.distanceIsEstimate && severity == Severity.danger) {
      return Severity.warning;
    }
    return severity;
  }
}

class HapticComposer {
  const HapticComposer();

  static const burst = Duration(milliseconds: 500);

  static const burstEvery = Duration(milliseconds: 2000);

  static bool rings(
    Hazard h, {
    required double cameraRingM,
    required double tofRingM,
  }) =>
      h.kind == HazardKind.dropOff ||
      h.severity == Severity.danger ||
      h.distanceM <= (h.distanceIsEstimate ? cameraRingM : tofRingM);

  HapticCommand compose(
    List<Hazard> hazards,
    HapticStrength strength, {
    Duration? dangerFor,
    double cameraRingM = 1.0,
    double tofRingM = 0.5,
  }) {
    final top = <Zone, Severity>{};
    for (final h in hazards) {
      if (h.severity < Severity.caution ||
          !rings(h, cameraRingM: cameraRingM, tofRingM: tofRingM)) {
        continue;
      }
      final current = top[h.zone];
      if (current == null || h.severity > current) top[h.zone] = h.severity;
    }
    if (top.isEmpty) return HapticCommand.silent;

    final scale = switch (strength) {
      HapticStrength.low => 0.8,
      HapticStrength.medium => 0.9,
      HapticStrength.high => 1.0,
    };
    int level(Zone z) => switch (top[z]) {
      null || Severity.info => 0,
      Severity.caution => (170 * scale).round(),
      Severity.warning => (220 * scale).round(),
      Severity.danger => 255,
    };

    final worst = top.values.reduce((a, b) => a > b ? a : b);
    if (worst == Severity.danger) {
      final phase =
          (dangerFor ?? Duration.zero).inMilliseconds %
          burstEvery.inMilliseconds;
      if (phase < burst.inMilliseconds) {
        return const HapticCommand(
          left: 255,
          center: 255,
          right: 255,
          pattern: HapticPattern.alarm,
        );
      }
    }
    return HapticCommand(
      left: level(Zone.left),
      center: level(Zone.center),
      right: level(Zone.right),
      pattern: worst >= Severity.warning
          ? HapticPattern.fastPulse
          : HapticPattern.slowPulse,
    );
  }
}
