import '../model/hazard.dart';
import '../model/settings.dart';

class Announcer {
  final _byTrack = <int, _Said>{};
  final _byPlace = <(HazardKind, Zone), _Said>{};
  Duration? _lastSpokeAt;
  Severity _lastSeverity = Severity.info;

  static const _minGap = Duration(milliseconds: 2400);
  static const _worseGap = Duration(milliseconds: 1500);

  static const _dangerRepeat = Duration(seconds: 5);

  static const _sameThingWithin = _dangerRepeat;

  /// Pass hazards in severity order. Look-ahead holds repeats while allowing new or worse alerts.
  Hazard? pick(
    List<Hazard> hazards,
    CaneSettings s,
    Duration now, {
    bool holdRepeats = false,
  }) {
    final live = {for (final h in hazards) h.id};
    _byTrack.removeWhere((id, _) => !live.contains(id));
    _byPlace.removeWhere((_, said) => now - said.at >= _sameThingWithin);

    for (final h in hazards) {
      if (!_due(h, s, now, holdRepeats: holdRepeats)) continue;
      final last = _lastSpokeAt;
      final gap = h.severity > _lastSeverity
          ? h.severity == Severity.danger
                ? Duration.zero
                : _worseGap
          : _minGap;
      if (last != null && now - last < gap) return null;
      _lastSeverity = h.severity;
      final said = _Said(h.severity, h.zone, now);
      _byTrack[h.id] = said;
      _byPlace[(h.kind, h.zone)] = said;
      _lastSpokeAt = now;
      return h;
    }
    return null;
  }

  void reset() {
    _byTrack.clear();
    _byPlace.clear();
    _lastSpokeAt = null;
  }

  bool _due(
    Hazard h,
    CaneSettings s,
    Duration now, {
    required bool holdRepeats,
  }) {
    final floor = s.verbosity == Verbosity.minimal
        ? Severity.warning
        : Severity.caution;
    if (h.severity < floor) return false;

    for (final MapEntry(key: (kind, zone), value: said) in _byPlace.entries) {
      if (zone == h.zone && h.severity <= said.severity && _covers(kind, h)) {
        return false;
      }
    }
    final said = _byTrack[h.id];
    if (said == null) return true;

    if (h.severity < said.severity &&
        now - said.at > const Duration(seconds: 5)) {
      said.severity = h.severity;
    }
    if (h.severity > said.severity) return true;
    if (h.zone != said.zone && h.severity >= Severity.warning) return true;
    if (holdRepeats) return false;

    final repeat = switch (h.severity) {
      Severity.danger => _dangerRepeat,
      Severity.warning =>
        s.verbosity == Verbosity.minimal ? null : const Duration(seconds: 7),
      Severity.caution =>
        s.verbosity == Verbosity.detailed ? const Duration(seconds: 10) : null,
      Severity.info => null,
    };
    return repeat != null && now - said.at >= repeat;
  }

  static bool _covers(HazardKind said, Hazard h) {
    if (said == h.kind) return true;
    const distinct = {HazardKind.dropOff, HazardKind.overhead};
    if (distinct.contains(said) || distinct.contains(h.kind)) return false;
    if (h.severity == Severity.danger) return true;
    const fixed = {
      HazardKind.obstacle,
      HazardKind.seating,
      HazardKind.streetFixture,
    };
    return fixed.contains(said) && fixed.contains(h.kind);
  }
}

class _Said {
  _Said(this.severity, this.zone, this.at);
  Severity severity;
  final Zone zone;
  final Duration at;
}
