import '../../l10n/copy.dart';
import '../model/hazard.dart';
import '../model/settings.dart';
import 'phrases.dart';

enum NearGround { level, unchecked }

/// Detail-frame sightings are spoken only. The pad uses confirmed tracks.
String composeLookAhead({
  required List<Hazard> tracked,
  required List<Observation> far,
  required bool cameraWorking,
  bool detailChecked = true,
  required NearGround ground,
  required bool caveat,
  required CaneSettings settings,
}) {
  final copy = copyFor(settings.language);
  final items = [...tracked];
  for (final o in far) {
    if (settings.mutedKinds.contains(o.kind)) continue;
    if (tracked.any((h) => _same(h, o))) continue;
    items.add(
      Hazard(
        id: -1,
        kind: o.kind,
        zone: o.bearingDeg < -12
            ? Zone.left
            : o.bearingDeg > 12
            ? Zone.right
            : Zone.center,
        bearingDeg: o.bearingDeg,
        distanceM: o.distanceM,
        closingSpeedMps: 0,
        severity: Severity.info,
        source: o.source,
        label: o.label,
        distanceIsEstimate: o.distanceIsEstimate,
        firstSeen: Duration.zero,
      ),
    );
  }
  items.sort((a, b) {
    final bySeverity = b.severity.index.compareTo(a.severity.index);
    return bySeverity != 0 ? bySeverity : a.distanceM.compareTo(b.distanceM);
  });

  final parts = <String>[
    for (final h in items.take(4)) Phrases.sceneHazard(h, settings),
  ];
  if (items.isEmpty && cameraWorking && detailChecked) {
    parts.add(copy.lookAheadNothing);
  }
  if (!items.any((h) => h.kind == HazardKind.dropOff)) {
    parts.add(switch (ground) {
      NearGround.level => copy.lookAheadGroundLevel,
      NearGround.unchecked => copy.lookAheadGroundUnknown,
    });
  }
  if (!cameraWorking) {
    parts.add(copy.lookAheadNoCamera);
  } else {
    if (!detailChecked) parts.add(copy.lookAheadDetailUnavailable);
    if (caveat) parts.add(copy.lookAheadCaveat);
  }
  return parts.join(' ');
}

bool _same(Hazard h, Observation o) {
  if (h.kind != o.kind) return false;
  if ((h.bearingDeg - o.bearingDeg).abs() > 12) return false;
  final ratio = o.distanceM / h.distanceM;
  return ratio > 0.6 && ratio < 1.6;
}
