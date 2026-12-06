import '../../l10n/copy.dart';
import '../../l10n/diagnostics.dart';

import 'package:flutter/material.dart';

import '../../core/guidance/engine.dart';
import '../../core/guidance/phrases.dart';
import '../../core/links/links.dart';
import '../../core/model/events.dart';
import '../../core/model/hazard.dart';
import '../theme.dart';
import 'controls.dart';

class CaneStatus extends StatelessWidget {
  const CaneStatus({super.key, required this.engine});
  final GuidanceEngine engine;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        engine,
        engine.sensor.state,
        engine.camera.state,
        engine.sensor.status,
        engine.camera.status,
        engine.sensor.error,
        engine.camera.error,
      ]),
      builder: (context, _) {
        final t = context.type;
        final c = context.colors;
        final (summary, severity) = switch (engine.mode) {
          GuidanceMode.full => (null, Severity.info),
          GuidanceMode.sensorOnly => (
            context.copy.sensorOnlySummary,
            Severity.warning,
          ),
          GuidanceMode.cameraOnly => (
            context.copy.cameraOnlySummary,
            Severity.warning,
          ),
          GuidanceMode.offline => (
            context.copy.offlineSummary,
            Severity.danger,
          ),
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (summary != null) ...[
              const SizedBox(height: 12),
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(color: c.inkFor(severity), width: 3),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(left: 12, top: 2, bottom: 2),
                  child: Text(
                    summary,
                    style: t.body.copyWith(color: c.inkFor(severity)),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            _SharedBattery(engine: engine),
            const SizedBox(height: 12),
            UnitStatusRow(
              link: engine.sensor,
              alive: engine.sensorAlive,
              icon: Icons.sensors_rounded,
              warning: _warnings([?_padWarning(context, engine.padRoute)]),
            ),
            const Divider(),
            UnitStatusRow(
              link: engine.camera,
              alive: engine.cameraAlive,
              icon: Icons.videocam_rounded,
              warning: _warnings([
                if (engine.vision == VisionState.failed)
                  context.copy.visionFailed,
                if (engine.vision == VisionState.slow) context.copy.visionSlow,
              ]),
            ),
          ],
        );
      },
    );
  }
}

String? _padWarning(BuildContext context, PadRouteState route) =>
    switch (route) {
      PadRouteState.failed => context.copy.padFailedWarning,
      PadRouteState.faulted => context.copy.padFaultWarning,
      _ => null,
    };

String? _warnings(List<String> all) => all.isEmpty ? null : all.join(' ');

class _SharedBattery extends StatelessWidget {
  const _SharedBattery({required this.engine});
  final GuidanceEngine engine;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.colors;
    final reports = [
      for (final link in [engine.sensor, engine.camera])
        if (link.state.value == LinkState.connected)
          if (link.status.value case final status? when status.batteryKnown)
            status,
    ]..sort((a, b) => a.batteryPercent.compareTo(b.batteryPercent));
    final status = reports.firstOrNull;
    final battery = status?.batteryPercent;
    final low = battery != null && battery <= 15;
    final charging = reports.any((report) => report.charging);
    final color = battery == null
        ? c.inkMuted
        : low
        ? c.dangerInk
        : c.accentInk;
    final statusNote = charging
        ? context.copy.charging
        : low
        ? context.copy.lowBattery
        : null;
    final reading = battery == null
        ? Text(
            context.copy.unavailable,
            style: t.heading.copyWith(color: color),
          )
        : Text(
            '$battery%',
            style: t.reading.copyWith(color: color, height: 1.0),
          );

    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.outline),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(17) / 17;
              final compact = constraints.maxWidth < 280 * scale;
              final labelRow = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      charging
                          ? Icons.battery_charging_full_rounded
                          : low
                          ? Icons.battery_alert_rounded
                          : Icons.battery_std_rounded,
                      color: color,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(context.copy.caneBattery, style: t.label),
                  ),
                ],
              );

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (compact) ...[
                    labelRow,
                    const SizedBox(height: 8),
                    reading,
                    if (statusNote != null) ...[
                      const SizedBox(height: 4),
                      Text(statusNote, style: t.small.copyWith(color: color)),
                    ],
                  ] else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              labelRow,
                              if (statusNote != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  statusNote,
                                  style: t.small.copyWith(color: color),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        reading,
                      ],
                    ),
                  if (battery != null) ...[
                    const SizedBox(height: 14),
                    ExcludeSemantics(
                      child: Container(
                        height: 10,
                        decoration: BoxDecoration(
                          color: c.raised,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        clipBehavior: Clip.antiAlias,
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: (battery / 100).clamp(0.0, 1.0),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class UnitStatusRow extends StatelessWidget {
  const UnitStatusRow({
    super.key,
    required this.link,
    required this.alive,
    required this.icon,
    this.warning,
  });

  final UnitLink link;
  final bool alive;
  final IconData icon;
  final String? warning;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.colors;
    final state = link.state.value;
    final status = link.status.value;
    final error = link.error.value;

    final (stateText, stateColor, stateIcon) = switch (state) {
      LinkState.connected when alive => (
        context.copy.connected,
        c.accentInk,
        Icons.check_circle_rounded,
      ),
      LinkState.connected => (
        context.copy.connectedNoData,
        c.cautionInk,
        Icons.warning_rounded,
      ),
      LinkState.connecting => (
        context.copy.connecting,
        c.inkMuted,
        Icons.bluetooth_searching_rounded,
      ),
      LinkState.disconnected => (
        context.copy.disconnected,
        c.dangerInk,
        Icons.link_off_rounded,
      ),
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(17) / 17;
        final inlineAction =
            state == LinkState.disconnected &&
            constraints.maxWidth >= 320 * scale;
        final connectButton = state == LinkState.disconnected
            ? BigButton(
                label: context.copy.connect,
                hint: context.copy.connectUnit(
                  Phrases.unitName(link.displayName, context.language),
                ),
                expand: !inlineAction,
                height: 48,
                onPressed: link.connect,
              )
            : null;

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ExcludeSemantics(
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.outline),
                      ),
                      child: Icon(icon, color: c.ink, size: 22),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: MergeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            Phrases.unitName(
                              link.displayName,
                              context.language,
                            ),
                            style: t.bodyStrong,
                          ),
                          const SizedBox(height: 3),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ExcludeSemantics(
                                    child: Icon(
                                      stateIcon,
                                      size: 16,
                                      color: stateColor,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      stateText,
                                      style: t.small.copyWith(
                                        color: stateColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (state == LinkState.connected &&
                                  status != null)
                                Text(
                                  '· v${status.firmwareLabel}',
                                  style: t.small,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (inlineAction && connectButton != null) ...[
                    const SizedBox(width: 12),
                    connectButton,
                  ],
                ],
              ),
              if (warning != null) ...[
                const SizedBox(height: 10),
                Text(warning!, style: t.small.copyWith(color: c.cautionInk)),
              ],
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(
                  localizedDiagnostic(error, context.language),
                  style: t.small.copyWith(color: c.dangerInk),
                ),
              ],
              if (!inlineAction && connectButton != null) ...[
                const SizedBox(height: 12),
                connectButton,
              ],
            ],
          ),
        );
      },
    );
  }
}
