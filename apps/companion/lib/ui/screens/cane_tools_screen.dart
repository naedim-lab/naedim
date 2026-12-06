import 'dart:math' as math;

import '../../l10n/copy.dart';

import 'package:flutter/material.dart';

import '../../app/controller.dart';
import '../../core/guidance/engine.dart';
import '../../core/guidance/phrases.dart';
import '../../core/model/settings.dart';
import '../../core/perception/detection.dart';
import '../../core/perception/motion.dart';
import '../../core/perception/tof_analyzer.dart';
import '../../core/sim/sim_world.dart';
import '../theme.dart';
import '../widgets/controls.dart';
import '../widgets/motion_status.dart';
import '../widgets/pad_test.dart';
import '../widgets/test_bed.dart';

class CaneToolsScreen extends StatelessWidget {
  const CaneToolsScreen({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Insets.page - 12,
                Insets.screenTop,
                Insets.page,
                0,
              ),
              child: PageTitle(
                context.copy.testsDemo,
                onBack: () => Navigator.of(context).maybePop(),
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: controller.engine,
                builder: (context, _) => ListView(
                  padding: const EdgeInsets.fromLTRB(
                    Insets.page,
                    12,
                    Insets.page,
                    Insets.screenBottom + 12,
                  ),
                  children: [
                    TestBed(controller: controller),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 22),
                      child: Divider(),
                    ),
                    Text(context.copy.testPad, style: context.type.heading),
                    const SizedBox(height: 12),
                    PadTest(engine: controller.engine, buttonHeight: 58),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 22),
                      child: Divider(),
                    ),
                    Text(
                      context.copy.sweepCalibration,
                      style: context.type.heading,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      context.copy.sweepCalibrationNote,
                      style: context.type.small,
                    ),
                    const SizedBox(height: 14),
                    _SweepCalibrationPanel(controller: controller),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 22),
                      child: Divider(),
                    ),
                    Text(
                      context.copy.whatCaneSees,
                      style: context.type.heading,
                    ),
                    const SizedBox(height: 14),
                    _SensorView(engine: controller.engine),
                    if (controller.sim != null) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 22),
                        child: Divider(),
                      ),
                      Text(context.copy.demoCane, style: context.type.heading),
                      const SizedBox(height: 14),
                      _DemoControls(controller: controller),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SensorView extends StatelessWidget {
  const _SensorView({required this.engine});
  final GuidanceEngine engine;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.colors;
    final analysis = engine.tofAnalysis;
    final detections = engine.detections;
    final named = [
      for (final d in detections)
        if (hazardClasses.containsKey(d.label)) d.label,
    ];
    final cells = analysis.cells;
    final obstacles = cells
        .where((k) => k == CellKind.obstacle || k == CellKind.overhead)
        .length;
    final drops = cells.where((k) => k == CellKind.dropOff).length;

    return Semantics(
      container: true,
      label: context.copy.sensorDescription(
        !engine.sensorAlive
            ? context.copy.noData
            : obstacles == 0 && drops == 0
            ? !analysis.pathGroundSeen
                  ? context.copy.nothingInView
                  : context.copy.onlyGround
            : context.copy.sensorZones(obstacles, drops),
        !engine.cameraAlive
            ? context.copy.noData
            : engine.vision == VisionState.starting
            ? context.copy.recognitionStarting
            : !engine.visionOk
            ? context.copy.recognitionTooSlow
            : named.isEmpty
            ? context.copy.nothingRecognised
            : named
                  .map(
                    (name) => Phrases.label(
                      name,
                      hazardClasses[name]!.kind,
                      context.language,
                    ),
                  )
                  .join(', '),
      ),
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.copy.distanceSensor, style: t.bodyStrong),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.outline),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: SizedBox(
                      width: 144,
                      height: 144,
                      child: CustomPaint(
                        painter: _GridPainter(analysis, c, engine.sensorAlive),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Legend(
                        color: c.accentInk,
                        label: context.copy.ground,
                        mark: _Mark.dot,
                      ),
                      _Legend(
                        color: c.caution,
                        label: context.copy.obstacle,
                        mark: _Mark.square,
                      ),
                      _Legend(
                        color: c.ink,
                        label: context.copy.overhead,
                        mark: _Mark.bar,
                      ),
                      _Legend(
                        color: c.danger,
                        label: context.copy.drop,
                        mark: _Mark.cross,
                      ),
                      _Legend(
                        color: c.control,
                        label: context.copy.noReading,
                        mark: _Mark.none,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(context.copy.camera, style: t.bodyStrong),
            const SizedBox(height: 10),
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.outline),
              ),
              child: Padding(
                padding: const EdgeInsets.all(1),
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (engine.lastJpeg != null)
                          Image.memory(
                            engine.lastJpeg!,
                            fit: BoxFit.fill,
                            gaplessPlayback: true,
                          )
                        else
                          ColoredBox(color: c.surface),
                        CustomPaint(
                          painter: _BoxPainter(
                            detections,
                            engine.estimateDistanceM,
                            engine.settings.unit,
                            c,
                            t,
                            engine.cameraAlive,
                            simulated: engine.lastJpeg == null,
                            crop: engine.lastJpeg == null
                                ? null
                                : engine.activeStreamCrop,
                            language: context.language,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _Mark { dot, square, bar, cross, none }

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label, required this.mark});
  final Color color;
  final String label;
  final _Mark mark;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        SizedBox(
          width: 18,
          height: 18,
          child: CustomPaint(
            painter: _MarkPainter(mark, color, context.colors),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(child: Text(label, style: context.type.small)),
      ],
    ),
  );
}

void _paintMark(Canvas canvas, Rect r, _Mark mark, Color color, CaneColors c) {
  final rr = RRect.fromRectAndRadius(r.deflate(1.5), const Radius.circular(4));
  switch (mark) {
    case _Mark.none:
      canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = c.control.withValues(alpha: 0.6),
      );
    case _Mark.dot:
      canvas.drawRRect(rr, Paint()..color = c.raised);
      canvas.drawCircle(r.center, r.width * 0.14, Paint()..color = color);
    case _Mark.square:
      canvas.drawRRect(rr, Paint()..color = color);
    case _Mark.bar:
      canvas.drawRRect(rr, Paint()..color = color);
      canvas.drawRect(
        Rect.fromCenter(
          center: r.center,
          width: r.width * 0.5,
          height: r.height * 0.16,
        ),
        Paint()..color = c.bg,
      );
    case _Mark.cross:
      canvas.drawRRect(rr, Paint()..color = color);
      final p = Paint()
        ..color = c.onDanger
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      final d = r.width * 0.2;
      canvas.drawLine(r.center - Offset(d, d), r.center + Offset(d, d), p);
      canvas.drawLine(r.center - Offset(d, -d), r.center + Offset(d, -d), p);
  }
}

(_Mark, Color) _markFor(CellKind kind, CaneColors c) => switch (kind) {
  CellKind.unknown => (_Mark.none, c.control),
  CellKind.ground => (_Mark.dot, c.accentInk),
  CellKind.obstacle => (_Mark.square, c.caution),
  CellKind.overhead => (_Mark.bar, c.ink),
  CellKind.dropOff => (_Mark.cross, c.danger),
};

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.mark, this.color, this.colors);
  final _Mark mark;
  final Color color;
  final CaneColors colors;

  @override
  void paint(Canvas canvas, Size size) =>
      _paintMark(canvas, Offset.zero & size, mark, color, colors);

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.mark != mark || old.color != color;
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.analysis, this.colors, this.alive);
  final TofAnalysis analysis;
  final CaneColors colors;
  final bool alive;

  @override
  void paint(Canvas canvas, Size size) {
    final cols = analysis.cols == 0 ? 8 : analysis.cols;
    final rows = analysis.rows == 0 ? 8 : analysis.rows;
    final w = size.width / cols;
    final h = size.height / rows;
    for (var r = 0; r < rows; r++) {
      for (var col = 0; col < cols; col++) {
        final kind = alive && analysis.cells.isNotEmpty
            ? analysis.cells[r * cols + col]
            : CellKind.unknown;
        final (mark, color) = _markFor(kind, colors);
        _paintMark(
          canvas,
          Rect.fromLTWH(col * w, r * h, w, h),
          mark,
          color,
          colors,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => true;
}

void _paintDashed(Canvas canvas, Rect r, CaneColors c) {
  const dash = 6.0, gap = 5.0;
  final path = Path();
  for (final side in (Path()..addRect(r)).computeMetrics()) {
    for (var at = 0.0; at < side.length; at += dash + gap) {
      path.addPath(side.extractPath(at, at + dash), Offset.zero);
    }
  }
  for (final (color, width) in [(c.bg, 3.0), (c.ink, 1.5)]) {
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color.withValues(alpha: 0.8),
    );
  }
}

class _BoxPainter extends CustomPainter {
  _BoxPainter(
    this.detections,
    this.distanceOf,
    this.unit,
    this.colors,
    this.type,
    this.alive, {
    required this.simulated,
    required this.crop,
    required this.language,
  });
  final List<Detection> detections;
  final double? Function(Detection) distanceOf;
  final DistanceUnit unit;
  final CaneColors colors;
  final CaneType type;
  final bool alive;
  final bool simulated;

  final Rect? crop;
  final AppLanguage language;

  @override
  void paint(Canvas canvas, Size size) {
    final c = colors;
    if (simulated) {
      canvas.drawLine(
        Offset(0, size.height * 0.5),
        Offset(size.width, size.height * 0.5),
        Paint()
          ..color = c.control
          ..strokeWidth = 1,
      );
    }
    void label(String text, Offset at, {Color? bg, Color? fg}) {
      final p = TextPainter(
        text: TextSpan(
          text: text,
          style: type.small.copyWith(fontSize: 15, color: fg ?? c.ink),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: size.width - 16);
      final rect = Rect.fromLTWH(at.dx, at.dy, p.width + 12, p.height + 6);
      if (bg != null) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(6)),
          Paint()..color = bg,
        );
      }
      p.paint(canvas, at + const Offset(6, 3));
    }

    if (!alive) {
      label(copyFor(language).noPicture, const Offset(8, 8));
      return;
    }
    if (simulated) label(copyFor(language).simulatedCamera, const Offset(8, 8));
    final crop = this.crop;
    if (crop != null) {
      _paintDashed(
        canvas,
        Rect.fromLTRB(
          crop.left * size.width,
          crop.top * size.height,
          crop.right * size.width,
          crop.bottom * size.height,
        ),
        c,
      );
    }

    for (final d in detections) {
      if (!hazardClasses.containsKey(d.label)) continue;
      final r = Rect.fromLTRB(
        d.box.left * size.width,
        d.box.top * size.height,
        d.box.right * size.width,
        d.box.bottom * size.height,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(4)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = c.accentInk,
      );
      final name = Phrases.label(
        d.label,
        hazardClasses[d.label]!.kind,
        language,
      );
      final distance = distanceOf(d);
      label(
        distance == null
            ? name
            : '$name ~${Phrases.distanceCompact(distance, unit)}',
        Offset(
          r.left.clamp(0, math.max(0.0, size.width - 160)),
          (r.top - 26).clamp(30, size.height - 26),
        ),
        bg: c.accent,
        fg: c.onAccent,
      );
    }
  }

  @override
  bool shouldRepaint(_BoxPainter old) => true;
}

class _DemoControls extends StatelessWidget {
  const _DemoControls({required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim!;
    final t = context.type;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChoiceRow<SimScenario>(
          label: context.copy.street,
          value: sim.world.scenario,
          options: [
            (SimScenario.cityWalk, context.copy.city),
            (SimScenario.crossing, context.copy.crossing),
            (SimScenario.openPath, context.copy.quiet),
          ],
          onChanged: sim.loadScenario,
        ),
        const SizedBox(height: 6),
        Text(
          sim.world.scenario == SimScenario.cityWalk
              ? context.copy.cityDescription
              : sim.world.scenario == SimScenario.openPath
              ? context.copy.quietDescription
              : context.copy.crossingDescription,
          style: t.small,
        ),
        const SizedBox(height: 12),
        SwitchRow(
          label: context.copy.sensorPower,
          note: context.copy.sensorPowerNote,
          value: sim.sensorPowered,
          onChanged: (v) => sim.sensorPowered = v,
        ),
        const Divider(),
        SwitchRow(
          label: context.copy.cameraPower,
          note: context.copy.cameraPowerNote,
          value: sim.cameraPowered,
          onChanged: (v) => sim.cameraPowered = v,
        ),
        const Divider(),
        SwitchRow(
          label: context.copy.sweepWide,
          note: context.copy.sweepWideNote,
          value: sim.sweepAmplitudeDeg > 20,
          onChanged: (v) => sim.sweepAmplitudeDeg = v ? 45 : 14,
        ),
        const Divider(),
        SwitchRow(
          label: context.copy.brightSun,
          note: context.copy.brightSunNote,
          value: sim.tofRangeM < 2,
          onChanged: (v) => sim.tofRangeM = v ? 1.1 : 3.4,
        ),
        const SizedBox(height: 14),
        BigButton(
          label: sim.world.caneDropped
              ? context.copy.pickUp
              : context.copy.dropCane,
          hint: sim.world.caneDropped ? null : context.copy.dropHint,
          icon: sim.world.caneDropped
              ? Icons.north_rounded
              : Icons.south_rounded,
          height: 52,
          onPressed: sim.world.caneDropped ? sim.pickUpCane : sim.dropCane,
        ),
      ],
    );
  }
}

class _SweepCalibrationPanel extends StatelessWidget {
  const _SweepCalibrationPanel({required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final engine = controller.engine;
    final copy = context.copy;
    final saved = controller.settings.sweepCalibration;
    final c = engine.calibration;
    final status = switch (c?.step) {
      CalibrationStep.usual => copy.calibrationUsualStatus(c!.remaining),
      CalibrationStep.wide => copy.calibrationWideStatus(c!.remaining),
      CalibrationStep.failed => switch (c!.problem) {
        CalibrationProblem.notWider => copy.calibrationNotWiderSpoken,
        _ => copy.calibrationTooFewSpoken,
      },
      _ =>
        saved == null
            ? copy.calibrationNone
            : copy.calibrationSaved(
                saved.usualDeg.round(),
                saved.wideDeg.round(),
              ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MotionStatus(engine: engine, liveRegion: !engine.calibrating),
        const SizedBox(height: 12),
        SweepReadings(engine: engine),
        const SizedBox(height: 14),
        Semantics(
          liveRegion: true,
          child: Text(status, style: context.type.small),
        ),
        if (!engine.calibrating && !engine.sensorAlive) ...[
          const SizedBox(height: 6),
          Text(copy.calibrationNeedsSensor, style: context.type.small),
        ],
        const SizedBox(height: 12),
        if (engine.calibrating)
          BigButton(
            label: copy.stop,
            icon: Icons.stop_rounded,
            height: 52,
            onPressed: engine.cancelSweepCalibration,
          )
        else
          BigButton(
            label: copy.startCalibration,
            icon: Icons.swap_horiz_rounded,
            height: 52,
            onPressed: engine.sensorAlive ? engine.startSweepCalibration : null,
          ),
        if (saved != null && !engine.calibrating) ...[
          const SizedBox(height: 10),
          BigButton(
            label: copy.forgetCalibration,
            height: 52,
            onPressed: () =>
                controller.update((s) => s.copyWith(sweepCalibration: null)),
          ),
        ],
      ],
    );
  }
}
