import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../app/controller.dart';
import '../../core/guidance/engine.dart';
import '../../core/guidance/phrases.dart';
import '../../core/links/links.dart';
import '../../core/model/events.dart';
import '../../core/model/hazard.dart';
import '../../l10n/copy.dart';
import '../field_view.dart';
import '../theme.dart';
import '../widgets/brand_mark.dart';
import '../widgets/controls.dart';
import '../widgets/look_ahead_button.dart';
import '../widgets/motion_status.dart';
import '../widgets/severity.dart';

GuideTone guideTone(GuidanceEngine engine) {
  if (!engine.running || engine.mode == GuidanceMode.offline) {
    return GuideTone.neutral;
  }
  final h = engine.primary;
  if (h != null) {
    return h.severity >= Severity.danger ? GuideTone.stop : GuideTone.caution;
  }
  if (engine.mode == GuidanceMode.cameraOnly) return GuideTone.neutral;
  return engine.tofFresh && engine.tofAnalysis.pathGroundSeen
      ? GuideTone.clear
      : GuideTone.neutral;
}

bool _stackActions(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) > 22 ||
    MediaQuery.sizeOf(context).width < 340;

class GuideScreen extends StatefulWidget {
  const GuideScreen({
    super.key,
    required this.controller,
    required this.onOpenCane,
    required this.onOpenSettings,
  });

  final AppController controller;
  final VoidCallback onOpenCane;
  final VoidCallback onOpenSettings;

  @override
  State<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends State<GuideScreen> {
  final _scroll = ScrollController();
  final _headline = GlobalKey();
  int? _revealed;
  double? _revealedAt;
  bool _userScrolling = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _reveal(int? alert, double height) {
    if (alert == null) {
      _revealed = null;
      return;
    }
    if (_userScrolling) return;
    if (alert == _revealed && height == _revealedAt) return;
    final target = _headline.currentContext;
    if (target == null || !_scroll.hasClients) return;
    _revealed = alert;
    _revealedAt = height;
    Scrollable.ensureVisible(
      target,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
    Scrollable.ensureVisible(
      target,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final engine = controller.engine;
    return ListenableBuilder(
      listenable: engine,
      builder: (context, _) {
        final stage = context.colors.stage(guideTone(engine));
        // Use IMU availability here so late BLE batches do not hide the button under the user's finger.
        final manualLook = engine.cameraAlive && !engine.imuAlive;
        final large = MediaQuery.textScalerOf(context).scale(16) > 22;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Insets.page,
                Insets.screenTop,
                Insets.page,
                0,
              ),
              child: _Header(
                controller: controller,
                stage: stage,
                onOpenCane: widget.onOpenCane,
                onOpenSettings: widget.onOpenSettings,
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final alert = engine.running ? engine.primary?.id : null;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _reveal(alert, box.maxHeight);
                  });
                  final reserved = large ? 172.0 : 168.0;
                  final ring = (box.maxHeight - reserved)
                      .clamp(large ? 156.0 : 220.0, 350.0)
                      .clamp(0.0, box.maxWidth - 2 * Insets.page);
                  final labelInRing = !large && ring >= 200;
                  return NotificationListener<UserScrollNotification>(
                    onNotification: (n) {
                      _userScrolling = n.direction != ScrollDirection.idle;
                      return false;
                    },
                    child: Scrollbar(
                      controller: _scroll,
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        controller: _scroll,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: box.maxHeight),
                          child: IntrinsicHeight(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 4,
                                    ),
                                    child: Center(
                                      child: _Ring(
                                        engine: engine,
                                        stage: stage,
                                        size: ring,
                                        showLabel: labelInRing,
                                      ),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    Insets.page,
                                    0,
                                    Insets.page,
                                    4,
                                  ),
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minHeight: large ? 0 : 140,
                                    ),
                                    child: Align(
                                      alignment: Alignment.bottomLeft,
                                      child: _Readout(
                                        engine: engine,
                                        stage: stage,
                                        headlineKey: _headline,
                                        showSeverityLabel: !labelInRing,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Insets.page,
                  8,
                  Insets.page,
                  Insets.screenBottom - 6,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (manualLook) ...[
                      LookAheadButton(engine: engine),
                      const SizedBox(height: 8),
                    ],
                    _Actions(engine: engine, stage: stage),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.controller,
    required this.stage,
    required this.onOpenCane,
    required this.onOpenSettings,
  });
  final AppController controller;
  final GuideStage stage;
  final VoidCallback onOpenCane;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: BrandMark(color: stage.ink),
              ),
            ),
            Semantics(
              label: context.copy.settings,
              child: IconButton(
                tooltip: context.copy.settings,
                color: stage.ink,
                padding: EdgeInsets.zero,
                alignment: Alignment.centerRight,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(Icons.tune_rounded, size: 24),
                onPressed: onOpenSettings,
              ),
            ),
          ],
        ),
        _ConnectionStatus(
          engine: controller.engine,
          stage: stage,
          onTap: onOpenCane,
        ),
      ],
    );
  }
}

class _ConnectionStatus extends StatelessWidget {
  const _ConnectionStatus({
    required this.engine,
    required this.stage,
    required this.onTap,
  });
  final GuidanceEngine engine;
  final GuideStage stage;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      engine.sensor.state,
      engine.camera.state,
      engine.sensor.status,
      engine.camera.status,
    ]),
    builder: (context, _) {
      final c = context.colors;
      final copy = context.copy;
      final connecting =
          engine.sensor.state.value == LinkState.connecting ||
          engine.camera.state.value == LinkState.connecting;
      final (text, color, icon) = switch (engine.mode) {
        GuidanceMode.full => (
          copy.caneConnected,
          c.accentInk,
          Icons.check_circle_outline_rounded,
        ),
        GuidanceMode.sensorOnly => (
          copy.sensorOnly,
          c.cautionInk,
          Icons.warning_amber_rounded,
        ),
        GuidanceMode.cameraOnly => (
          copy.cameraOnly,
          c.cautionInk,
          Icons.warning_amber_rounded,
        ),
        GuidanceMode.offline when connecting => (
          copy.connectingCane,
          c.inkMuted,
          Icons.bluetooth_searching_rounded,
        ),
        GuidanceMode.offline => (
          copy.caneDisconnected,
          c.dangerInk,
          Icons.link_off_rounded,
        ),
      };
      final reports = [
        for (final link in [engine.sensor, engine.camera])
          if (link.state.value == LinkState.connected)
            if (link.status.value case final status? when status.batteryKnown)
              status,
      ]..sort((a, b) => a.batteryPercent.compareTo(b.batteryPercent));
      final battery = reports.firstOrNull?.batteryPercent;
      final charging = reports.any((report) => report.charging);
      final low = battery != null && battery <= 15;
      final flood = stage.flooded;
      final statusColor = flood ? stage.ink : color;
      final batteryColor = flood
          ? stage.ink
          : low
          ? c.dangerInk
          : c.inkMuted;
      final batteryLabel = [
        '${copy.caneBattery} ${battery == null ? copy.unavailable : '$battery%'}',
        if (charging) copy.charging,
        if (low) copy.lowBattery,
      ].join('. ');

      return Semantics(
        button: true,
        label: copy.opensOverview('$text. $batteryLabel'),
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Icon(icon, size: 20, color: statusColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        engine.mode == GuidanceMode.full
                            ? copy.connected
                            : text,
                        style: context.type.small.copyWith(color: statusColor),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Icon(
                      battery == null
                          ? Icons.battery_unknown_rounded
                          : charging
                          ? Icons.battery_charging_full_rounded
                          : low
                          ? Icons.battery_alert_rounded
                          : Icons.battery_std_rounded,
                      size: 20,
                      color: batteryColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      battery == null ? '—' : '$battery%',
                      style: context.type.tag.copyWith(color: batteryColor),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: flood ? stage.ink : c.inkMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _Ring extends StatelessWidget {
  const _Ring({
    required this.engine,
    required this.stage,
    required this.size,
    required this.showLabel,
  });
  final GuidanceEngine engine;
  final GuideStage stage;
  final double size;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final active = engine.running && engine.mode != GuidanceMode.offline;
    final h = active ? engine.primary : null;
    final icon = !engine.running
        ? Icons.pause_rounded
        : engine.mode == GuidanceMode.offline
        ? Icons.link_off_rounded
        : h != null
        ? severityIcon(h.severity)
        : engine.mode == GuidanceMode.cameraOnly
        ? Icons.videocam_outlined
        : stage.tone == GuideTone.clear
        ? Icons.check_rounded
        : Icons.more_horiz_rounded;
    final copy = context.copy;
    final label = !showLabel || h == null
        ? null
        : h.severity == Severity.danger
        ? copy.stop
        : Phrases.severity(h.severity, engine.settings.language);
    return FieldView(
      hazards: engine.hazards,
      haptics: engine.haptics,
      settings: engine.settings,
      active: active,
      checkedZones: engine.tofFresh
          ? engine.tofAnalysis.checkedZones
          : const {},
      padActive: engine.padRoute == PadRouteState.confirmed,
      centerIcon: icon,
      centerLabel: label,
      foreground: stage.ink,
      mutedForeground: stage.muted,
      size: size,
    );
  }
}

class _Readout extends StatelessWidget {
  const _Readout({
    required this.engine,
    required this.stage,
    required this.headlineKey,
    required this.showSeverityLabel,
  });
  final GuidanceEngine engine;
  final GuideStage stage;
  final Key headlineKey;
  final bool showSeverityLabel;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final h = engine.primary;
    final settings = engine.settings;
    final copy = context.copy;
    final large = MediaQuery.textScalerOf(context).scale(16) > 22;
    final ink = stage.ink;
    final String spoken;
    final Widget body;

    Widget quiet(String title, String? note) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: (large ? t.title : t.display).copyWith(color: ink)),
        if (note != null) ...[
          const SizedBox(height: 6),
          Text(note, style: t.body.copyWith(color: stage.muted)),
        ],
      ],
    );

    if (!engine.running) {
      spoken = '${copy.pausedSpoken} ${copy.pausedNote}';
      body = quiet(copy.paused, copy.pausedNote);
    } else if (engine.mode == GuidanceMode.offline) {
      spoken = copy.offlineSpoken;
      body = quiet(copy.caneDisconnected, copy.offlineNote);
    } else if (h == null && engine.mode == GuidanceMode.cameraOnly) {
      spoken = copy.cameraOnlyNote;
      body = quiet(copy.cameraOnly, copy.cameraOnlyNote);
    } else if (h == null &&
        !(engine.tofFresh && engine.tofAnalysis.pathGroundSeen)) {
      spoken = '${copy.groundUncheckedNote} ${copy.sceneNothingNear}';
      body = quiet(copy.nothingDetected, copy.groundUncheckedNote);
    } else if (h == null) {
      final range = Phrases.distanceCompact(
        settings.alertRangeM,
        settings.unit,
      );
      final sensorOnly = engine.mode == GuidanceMode.sensorOnly;
      spoken = sensorOnly
          ? copy.clearSensorSpoken
          : '${copy.clearSpoken} ${copy.watching(range)}';
      body = quiet(
        copy.clear,
        sensorOnly ? copy.watchingUnnamed(range) : copy.watching(range),
      );
    } else {
      final title = Phrases.headline(h, settings.language);
      final severityWord = h.severity == Severity.danger
          ? copy.stop
          : Phrases.severity(h.severity, settings.language);
      spoken =
          '$severityWord. $title, '
          '${h.distanceIsEstimate ? copy.aboutPrefix : ''}'
          '${Phrases.distance(h.distanceM, settings.unit, settings.language)}.';
      final reading =
          '${h.distanceIsEstimate ? '~' : ''}'
          '${Phrases.distanceCompact(h.distanceM, settings.unit)}';
      final split = reading.lastIndexOf(' ');
      final numberStyle = (large ? t.reading : t.numeral.copyWith(fontSize: 56))
          .copyWith(color: ink);
      final distance = Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: split < 0 ? reading : reading.substring(0, split),
              style: numberStyle,
            ),
            if (split >= 0)
              TextSpan(
                text: ' ${reading.substring(split + 1)}',
                style: (large ? t.heading : t.title).copyWith(color: ink),
              ),
          ],
        ),
      );
      final headline = Text(
        title,
        style: (large ? t.bodyStrong.copyWith(height: 1.15) : t.display)
            .copyWith(color: ink),
      );
      final severityLine = Text(
        severityWord,
        style: t.label.copyWith(
          fontSize: large ? 16 : 17,
          height: 1.15,
          color: ink,
        ),
      );
      final alertHead = showSeverityLabel
          ? Column(
              key: headlineKey,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [severityLine, const SizedBox(height: 2), headline],
            )
          : KeyedSubtree(key: headlineKey, child: headline);
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: large
            ? [alertHead, const SizedBox(height: 6), distance]
            : showSeverityLabel
            ? [alertHead, const SizedBox(height: 6), distance]
            : [distance, const SizedBox(height: 6), alertHead],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          label: spoken,
          // Enable live announcements only when the separate speech engine is off.
          liveRegion: !settings.speechEnabled,
          child: ExcludeSemantics(child: body),
        ),
        if (engine.sensorAlive) ...[
          const SizedBox(height: 8),
          MotionStatus(engine: engine, color: stage.muted),
        ],
      ],
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.engine, required this.stage});
  final GuidanceEngine engine;
  final GuideStage stage;

  @override
  Widget build(BuildContext context) {
    final copy = context.copy;
    final running = engine.running;
    final stacked = _stackActions(context);
    final pause = StageButton(
      label: running ? copy.pauseGuidance : copy.startGuidance,
      icon: running ? Icons.pause_rounded : Icons.play_arrow_rounded,
      tone: StageButtonTone.primary,
      ink: stage.ink,
      canvas: stage.bg,
      onPressed: running ? engine.pause : engine.start,
    );
    final around = StageButton(
      label: copy.aroundMe,
      hint: copy.aroundMeHint,
      icon: Icons.record_voice_over_rounded,
      ink: stage.ink,
      canvas: stage.bg,
      onPressed: () => engine.describeScene(),
    );
    final sos = StageButton(
      label: copy.sos,
      hint: copy.sosHint,
      icon: Icons.emergency_rounded,
      tone: StageButtonTone.sos,
      ink: stage.ink,
      canvas: stage.bg,
      onPressed: () => engine.triggerEmergency(EmergencyReason.manual),
    );
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          pause,
          const SizedBox(height: 6),
          around,
          const SizedBox(height: 6),
          sos,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pause,
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(flex: 3, child: around),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: sos),
          ],
        ),
      ],
    );
  }
}
