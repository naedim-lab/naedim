import 'package:flutter/material.dart';

import '../../core/guidance/engine.dart';
import '../../core/perception/motion.dart';
import '../../l10n/copy.dart';
import '../theme.dart';

class MotionStatus extends StatelessWidget {
  const MotionStatus({
    super.key,
    required this.engine,
    this.liveRegion = false,
    this.color,
  });

  final GuidanceEngine engine;

  final bool liveRegion;

  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final copy = context.copy;
    final motion = engine.motion;
    final (state, icon) = switch (motion.state) {
      MotionState.unknown => (copy.motionUnknown, Icons.help_outline_rounded),
      MotionState.stationary => (
        copy.motionStationary,
        Icons.horizontal_rule_rounded,
      ),
      MotionState.moving => (copy.motionMoving, Icons.open_with_rounded),
      MotionState.sweeping => (copy.motionSweeping, Icons.swap_horiz_rounded),
      MotionState.wideSweeping => (
        copy.motionWideSweeping,
        Icons.settings_ethernet_rounded,
      ),
    };
    final status = [state, if (engine.lookingAhead) copy.motionLookingAhead];
    final ink = color ?? c.inkMuted;
    final line = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 24, child: Icon(icon, size: 20, color: ink)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            status.join(' · '),
            style: context.type.small.copyWith(color: ink),
          ),
        ),
      ],
    );

    return Semantics(
      container: true,
      liveRegion: liveRegion,
      label: [copy.caneMotion, ...status].join('. '),
      excludeSemantics: true,
      child: line,
    );
  }
}

class SweepReadings extends StatelessWidget {
  const SweepReadings({super.key, required this.engine});
  final GuidanceEngine engine;

  @override
  Widget build(BuildContext context) {
    final copy = context.copy;
    final c = context.colors;
    final t = context.type;
    final imu = engine.imuAlive ? engine.lastImu : null;
    final stroke = engine.lastStroke;
    String? degrees(double? value) =>
        value == null ? null : '${value.toStringAsFixed(1)}°';
    final scalars = [
      (copy.sweepHeading, degrees(imu?.headingDeg)),
      (
        copy.sweepGyro,
        imu == null ? null : '${imu.gyroDps.toStringAsFixed(1)}°/s',
      ),
      (copy.sweepOffset, degrees(engine.sweepOffsetDeg)),
      (copy.sweepWidth, degrees(engine.motion.cycleDeg)),
      (copy.sweepBaseline, degrees(engine.baselineDeg)),
      (copy.sweepWideThreshold, degrees(engine.wideThresholdDeg)),
      (copy.imuSamples, '${engine.imuCount}'),
      (copy.imuGaps, '${engine.imuGapCount}'),
    ];
    final lastStroke = stroke == null
        ? null
        : '${degrees(stroke.amplitudeDeg)} · '
              '${stroke.durationMs.round()} ms · '
              '${stroke.valid ? copy.strokeValid : copy.strokeInvalid}';

    Widget metric(String label, String? value) => Semantics(
      container: true,
      label: '$label: ${value ?? copy.noReading}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: t.small),
          const SizedBox(height: 2),
          Text(value ?? copy.noReading, style: t.tag),
        ],
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
            final twoCol = constraints.maxWidth >= 260 * scale;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (twoCol)
                  for (var i = 0; i < scalars.length; i += 2) ...[
                    if (i > 0) const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: metric(scalars[i].$1, scalars[i].$2)),
                        const SizedBox(width: 16),
                        Expanded(
                          child: i + 1 < scalars.length
                              ? metric(scalars[i + 1].$1, scalars[i + 1].$2)
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ]
                else
                  for (var i = 0; i < scalars.length; i++) ...[
                    if (i > 0) const SizedBox(height: 10),
                    metric(scalars[i].$1, scalars[i].$2),
                  ],
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(),
                ),
                metric(copy.sweepLastStroke, lastStroke),
              ],
            );
          },
        ),
      ),
    );
  }
}
