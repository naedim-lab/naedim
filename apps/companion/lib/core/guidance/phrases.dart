import '../../l10n/copy.dart';
import '../model/hazard.dart';
import '../model/settings.dart';

abstract final class Phrases {
  static String zone(Zone z, [AppLanguage language = AppLanguage.en]) {
    final copy = copyFor(language);
    return switch (z) {
      Zone.left => copy.zoneLeft,
      Zone.center => copy.zoneCenter,
      Zone.right => copy.zoneRight,
    };
  }

  static String zoneShort(Zone z, [AppLanguage language = AppLanguage.en]) {
    final copy = copyFor(language);
    return switch (z) {
      Zone.left => copy.left,
      Zone.center => copy.ahead,
      Zone.right => copy.right,
    };
  }

  static String capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  static String distance(
    double metres,
    DistanceUnit unit, [
    AppLanguage language = AppLanguage.en,
  ]) {
    final copy = copyFor(language);
    if (unit == DistanceUnit.feet) {
      final feet = (metres * 3.28084).round();
      return feet < 3 ? copy.veryClose : copy.feetSpoken(feet);
    }
    if (metres < 0.75) return copy.veryClose;
    if (metres < 5) {
      final halves = (metres * 2).round();
      if (halves == 2) return copy.oneMeter;
      return copy.metersSpoken(
        halves.isEven ? '${halves ~/ 2}' : '${halves / 2}',
      );
    }
    return copy.metersSpoken('${metres.round()}');
  }

  static String distanceCompact(double metres, DistanceUnit unit) =>
      unit == DistanceUnit.feet
      ? '${(metres * 3.28084).round()} ft'
      : metres < 10
      ? '${metres.toStringAsFixed(1)} m'
      : '${metres.round()} m';

  static String label(
    String label,
    HazardKind kind, [
    AppLanguage language = AppLanguage.en,
  ]) {
    if (language == AppLanguage.en) return label;
    final c = copyFor(language);
    return switch (label) {
      'person' => c.person,
      'bicycle' => c.bicycle,
      'motorcycle' => c.motorcycle,
      'car' => c.car,
      'bus' => c.bus,
      'truck' => c.truck,
      'dog' => c.dog,
      'cat' => c.cat,
      'bench' => c.bench,
      'chair' => c.chair,
      'fire hydrant' => c.fireHydrant,
      'parking meter' => c.parkingMeter,
      'potted plant' => c.pottedPlant,
      'obstacle' => c.obstacleNoun,
      'overhead obstacle' => c.overheadNoun,
      'drop-off' => c.dropOffNoun,
      'pole' => c.pole,
      'branch' => c.branch,
      'barricade' => c.barricade,
      'bollard' => c.bollard,
      'cart' => c.cart,
      'kiosk' => c.kiosk,
      'sign board' => c.signBoard,
      'utility box' => c.utilityBox,
      'scooter' => c.scooter,
      'bus stop' => c.busStop,
      'stroller' => c.stroller,
      'table' => c.table,
      'traffic light' => c.trafficLight,
      'signal box' => c.signalBox,
      'traffic sign' => c.trafficSign,
      'tree' => c.tree,
      'wheelchair' => c.wheelchair,
      'sofa' => c.couch,
      'shelf' => c.shelf,
      'trash bin' => c.trashBin,
      'bag' => c.bag,
      'box' => c.box,
      'door' => c.door,
      'printer' => c.printer,
      'bed' => c.bed,
      'whiteboard' => c.whiteboard,
      _ => switch (kind) {
        HazardKind.obstacle => c.obstacleNoun,
        HazardKind.overhead => c.overheadNoun,
        HazardKind.dropOff => c.dropOffNoun,
        HazardKind.person => c.person,
        HazardKind.vehicle => c.car,
        HazardKind.cyclist => c.bicycle,
        HazardKind.animal => c.animals,
        HazardKind.seating => c.seating,
        HazardKind.streetFixture => c.fixtures,
      },
    };
  }

  static String headline(Hazard h, [AppLanguage language = AppLanguage.en]) =>
      copyFor(language).hazardHeadline(
        capitalize(label(h.label, h.kind, language)),
        zone(h.zone, language),
      );

  static String sceneHazard(Hazard h, CaneSettings s) =>
      copyFor(s.language).hazardBrief(headline(h, s.language));

  static String spoken(Hazard h, CaneSettings s) {
    final copy = copyFor(s.language);
    final base = headline(h, s.language);
    if (h.severity == Severity.danger) return copy.stopSpoken(base);
    if (s.verbosity == Verbosity.minimal) return copy.hazardBrief(base);
    return copy.hazardSpoken(
      base,
      s.verbosity == Verbosity.detailed && h.closingSpeedMps > 1.5
          ? copy.approaching
          : '',
    );
  }

  static String severity(Severity s, [AppLanguage language = AppLanguage.en]) {
    final copy = copyFor(language);
    return switch (s) {
      Severity.info => copy.noted,
      Severity.caution => copy.caution,
      Severity.warning => copy.warning,
      Severity.danger => copy.danger,
    };
  }

  static String kind(HazardKind k, [AppLanguage language = AppLanguage.en]) {
    final c = copyFor(language);
    return switch (k) {
      HazardKind.obstacle => c.obstacles,
      HazardKind.overhead => c.overheadObstacles,
      HazardKind.dropOff => c.dropOffs,
      HazardKind.person => c.people,
      HazardKind.vehicle => c.vehicles,
      HazardKind.cyclist => c.cycles,
      HazardKind.animal => c.animals,
      HazardKind.seating => c.seating,
      HazardKind.streetFixture => c.fixtures,
    };
  }

  static String unitName(String name, AppLanguage language) {
    final en = copyFor(AppLanguage.en);
    final copy = copyFor(language);
    if (name == en.sensorUnit) return copy.sensorUnit;
    if (name == en.cameraUnit) return copy.cameraUnit;
    return name;
  }
}
