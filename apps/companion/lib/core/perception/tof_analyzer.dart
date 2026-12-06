import 'dart:math' as math;

import '../model/hazard.dart';
import '../protocol/tof_frame.dart';
import 'geometry.dart';

enum CellKind { unknown, ground, obstacle, overhead, dropOff }

class TofAnalysis {
  const TofAnalysis({
    required this.observations,
    required this.cells,
    required this.cols,
    required this.rows,
    required this.groundSeen,
    this.pathGroundSeen = false,
    this.groundInView = false,
    this.checkedZones = const {},
  });

  static const empty = TofAnalysis(
    observations: [],
    cells: [],
    cols: 0,
    rows: 0,
    groundSeen: false,
  );

  final List<Observation> observations;

  final List<CellKind> cells;
  final int cols;
  final int rows;

  final bool groundSeen;

  final bool pathGroundSeen;

  final bool groundInView;

  final Set<Zone> checkedZones;
}

class TofAnalyzer {
  const TofAnalyzer({this.geometry = const CaneGeometry()});

  final CaneGeometry geometry;

  static const _overheadFloorM = 1.0;

  TofAnalysis analyze(
    TofFrame frame, {
    required double pitchDeg,
    double rollDeg = 0,
    double sweepDeg = 0,
    bool dropOffKnown = false,
  }) {
    final g = geometry;
    if (!pitchDeg.isFinite || !rollDeg.isFinite || !sweepDeg.isFinite) {
      return TofAnalysis.empty;
    }
    final h = g.sensorHeightM;
    final cells = List<CellKind>.filled(
      frame.cols * frame.rows,
      CellKind.unknown,
    );

    final hits = {for (final z in Zone.values) z: <_Hit>[]};
    final zoneGroundCells = {for (final z in Zone.values) z: 0};
    final drops = <_Hit>[];
    var groundCells = 0;
    var nearestGroundM = double.infinity;
    var nearLimitM = double.infinity;
    var groundInView = false;

    for (var r = 0; r < frame.rows; r++) {
      for (var c = 0; c < frame.cols; c++) {
        final measured = frame.rangeM(r, c);
        final dir = rayDirection(
          azimuthDeg: ((c + 0.5) / frame.cols - 0.5) * g.tofHFovDeg,
          elevationDeg: (0.5 - (r + 0.5) / frame.rows) * g.tofVFovDeg,
          pitchDeg: pitchDeg,
          rollDeg: rollDeg,
          yawDeg: sweepDeg,
        );
        final groundRange = dir.z < -0.02 ? h / -dir.z : double.infinity;
        if (groundRange <= g.tofMaxRangeM) groundInView = true;
        if (groundRange.isFinite) {
          final gx = dir.x * groundRange;
          final gy = dir.y * groundRange;
          if (gy > 0.05 && gx.abs() <= g.corridorHalfWidthM + 0.15) {
            nearLimitM = math.min(nearLimitM, math.sqrt(gx * gx + gy * gy));
          }
        }
        if (measured == null || measured > g.tofMaxRangeM) continue;
        final range = measured;
        final index = r * frame.cols + c;
        final x = dir.x * range;
        final y = dir.y * range;

        if (range < groundRange * 0.88 - 0.05) {
          final z = h + dir.z * range;
          if (y <= 0.05 || z < g.minObstacleHeightM) continue;
          if (z > g.walkerHeightM + 0.15) continue;
          if (x.abs() > 1.4) continue;
          hits[g.zoneForLateral(x)]!.add(
            _Hit(math.sqrt(x * x + y * y), z, degrees(math.atan2(x, y))),
          );
          cells[index] = z >= _overheadFloorM
              ? CellKind.overhead
              : CellKind.obstacle;
        } else if (range > groundRange * 1.12 + 0.08) {
          final gx = dir.x * groundRange;
          final gy = dir.y * groundRange;
          if (gy > 0.05 && gx.abs() <= g.corridorHalfWidthM + 0.15) {
            drops.add(
              _Hit(
                math.sqrt(gx * gx + gy * gy),
                0,
                degrees(math.atan2(gx, gy)),
              ),
            );
            cells[index] = CellKind.dropOff;
          }
        } else if (groundRange.isFinite) {
          cells[index] = CellKind.ground;
          groundCells++;
          if (y > 0.05) {
            final zone = g.zoneForLateral(x);
            zoneGroundCells[zone] = zoneGroundCells[zone]! + 1;
          }
          final d = math.sqrt(x * x + y * y);
          if (d < nearestGroundM) nearestGroundM = d;
        }
      }
    }

    final coarse = frame.cols * frame.rows <= 16;
    final minHits = coarse ? 1 : 2;
    final minDrops = coarse ? 2 : 3;

    final observations = <Observation>[];
    for (final zone in Zone.values) {
      final all = hits[zone]!;
      final low = all.where((h) => h.heightM < _overheadFloorM).toList();
      final high = all.where((h) => h.heightM >= _overheadFloorM).toList();
      _Hit? anchorOf(List<_Hit> list) {
        if (list.length < minHits) return null;
        list.sort((a, b) => a.distanceM.compareTo(b.distanceM));
        return list[minHits - 1];
      }

      final lowAnchor = anchorOf(low);
      final highAnchor = anchorOf(high);
      if (lowAnchor == null && highAnchor == null) {
        final mixed = anchorOf(all);
        if (mixed == null) continue;
        observations.add(
          Observation(
            kind: low.isEmpty ? HazardKind.overhead : HazardKind.obstacle,
            bearingDeg: mixed.bearingDeg,
            distanceM: mixed.distanceM,
            source: HazardSource.tof,
            label: low.isEmpty ? 'overhead obstacle' : 'obstacle',
          ),
        );
        continue;
      }
      if (lowAnchor != null) {
        observations.add(
          Observation(
            kind: HazardKind.obstacle,
            bearingDeg: lowAnchor.bearingDeg,
            distanceM: lowAnchor.distanceM,
            source: HazardSource.tof,
            label: 'obstacle',
          ),
        );
      }
      if (highAnchor != null &&
          (lowAnchor == null ||
              (highAnchor.distanceM - lowAnchor.distanceM).abs() > 0.15)) {
        observations.add(
          Observation(
            kind: HazardKind.overhead,
            bearingDeg: highAnchor.bearingDeg,
            distanceM: highAnchor.distanceM,
            source: HazardSource.tof,
            label: 'overhead obstacle',
          ),
        );
      }
    }

    final strays = [
      for (final zone in Zone.values)
        if (hits[zone]!.length < minHits) ...hits[zone]!,
    ]..sort((a, b) => a.distanceM.compareTo(b.distanceM));
    if (strays.length >= minHits) {
      final near = strays.first;
      final cluster = [
        for (final h in strays)
          if (h.distanceM - near.distanceM <= 0.3) h,
      ];
      if (cluster.length >= minHits) {
        final overhead = cluster.every((h) => h.heightM >= _overheadFloorM);
        observations.add(
          Observation(
            kind: overhead ? HazardKind.overhead : HazardKind.obstacle,
            bearingDeg:
                cluster.map((h) => h.bearingDeg).reduce((a, b) => a + b) /
                cluster.length,
            distanceM: cluster[minHits - 1].distanceM,
            source: HazardSource.tof,
            label: overhead ? 'overhead obstacle' : 'obstacle',
          ),
        );
      }
    }

    // Require nearer confirmed ground before inferring a drop-off. Wrong pitch or sensor height can also produce long returns.
    if (drops.length >= minDrops) {
      drops.sort((a, b) => a.distanceM.compareTo(b.distanceM));
      final edge = drops[minDrops - 1];
      final discontinuity = groundCells > 0 && nearestGroundM < edge.distanceM;
      if (discontinuity || dropOffKnown) {
        observations.add(
          Observation(
            kind: HazardKind.dropOff,
            bearingDeg: 0,
            distanceM: edge.distanceM,
            source: HazardSource.tof,
            label: 'drop-off',
            atNearLimit: drops.first.distanceM <= nearLimitM + 0.15,
          ),
        );
      }
    }

    final checkedZones = {
      for (final zone in Zone.values)
        if (zoneGroundCells[zone]! >= minHits) zone,
    };
    return TofAnalysis(
      observations: observations,
      cells: cells,
      cols: frame.cols,
      rows: frame.rows,
      groundSeen: groundCells > 0,
      pathGroundSeen: checkedZones.contains(Zone.center),
      groundInView: groundInView,
      checkedZones: checkedZones,
    );
  }
}

class _Hit {
  const _Hit(this.distanceM, this.heightM, this.bearingDeg);
  final double distanceM;
  final double heightM;
  final double bearingDeg;
}
