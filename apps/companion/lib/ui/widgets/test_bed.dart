import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/controller.dart';
import '../../core/model/settings.dart';
import '../../core/perception/detection.dart';
import '../../l10n/copy.dart';
import '../theme.dart';
import 'controls.dart';
import 'look_ahead_button.dart';

class TestBed extends StatefulWidget {
  const TestBed({super.key, required this.controller});
  final AppController controller;

  @override
  State<TestBed> createState() => _TestBedState();
}

class _TestBedState extends State<TestBed> {
  bool _busy = false;
  String? _report;

  Future<void> _benchmark() async {
    final controller = widget.controller;
    final factory = controller.services.modelDetector;
    if (factory == null) return;
    final model = controller.settings.visionModel;
    final captured = controller.engine.cameraAlive
        ? controller.engine.lastJpeg
        : null;
    controller.engine.pause();
    setState(() {
      _busy = true;
      _report = null;
    });
    ObjectDetector? detector;
    final report = <String, Object?>{
      'model': model.label,
      'build': kReleaseMode
          ? 'release'
          : kProfileMode
          ? 'profile'
          : 'debug',
      'source': captured == null ? 'bundled_bus' : 'camera_snapshot',
    };
    try {
      final jpeg =
          captured ??
          (await rootBundle.load('assets/models/bench_bus.jpg')).buffer
              .asUint8List();
      detector = factory(model);
      final watch = Stopwatch()..start();
      final detections = await detector
          .detect(jpeg)
          .timeout(const Duration(seconds: 30));
      final cold = watch.elapsedMicroseconds / 1000;
      final timings = <double>[];
      for (var i = 0; i < 28; i++) {
        watch.reset();
        await detector.detect(jpeg).timeout(const Duration(seconds: 10));
        if (i >= 3) timings.add(watch.elapsedMicroseconds / 1000);
      }
      timings.sort();
      report.addAll({
        'cold_ms': cold,
        'p50_ms': timings[12],
        'p95_ms': timings[23],
        'max_ms': timings.last,
        'detections': [
          for (final d in detections)
            {
              'label': d.label,
              'score': d.score,
              'box': [d.box.left, d.box.top, d.box.right, d.box.bottom],
            },
        ],
        'result': 'completed',
      });
    } catch (error) {
      report['result'] = 'failed';
      report['error'] = error.toString();
    } finally {
      unawaited(detector?.dispose());
      if (mounted) {
        setState(() {
          _busy = false;
          _report = const JsonEncoder.withIndent('  ').convert(report);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final engine = controller.engine;
    final copy = context.copy;
    final c = context.colors;
    final t = context.type;
    final hasBenchmark = controller.services.modelDetector != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(copy.testBed, style: t.heading),
        const SizedBox(height: 6),
        Text(copy.testBedNote, style: t.small),
        const SizedBox(height: 16),
        if (controller.services.phoneCameraLink != null) ...[
          ChoiceRow<bool>(
            label: copy.cameraSource,
            value: controller.usingPhoneCamera,
            options: [(false, copy.espCamera), (true, copy.phoneCamera)],
            onChanged: (phone) {
              if (!_busy) controller.selectPhoneCamera(phone);
            },
          ),
          if (engine.camera.error.value case final error?) ...[
            const SizedBox(height: 6),
            Text(
              '${copy.phoneCameraError} · $error',
              style: t.small.copyWith(color: c.dangerInk),
            ),
          ],
          const SizedBox(height: 14),
        ],
        ChoiceRow<VisionModel>(
          label: copy.testBed,
          showLabel: false,
          value: controller.settings.visionModel,
          options: [
            for (final model in VisionModel.values) (model, model.label),
          ],
          onChanged: (value) {
            if (!_busy) {
              controller.update((s) => s.copyWith(visionModel: value));
            }
          },
        ),
        if (engine.lastInferenceMs != null ||
            engine.lastInferenceError != null) ...[
          const SizedBox(height: 10),
          if (engine.lastInferenceMs != null)
            Text(
              '${copy.inferenceTime} · ${engine.lastInferenceMs} ms',
              style: t.small,
            ),
          if (engine.lastInferenceError != null)
            Text(
              '${copy.inferenceError} · ${engine.lastInferenceError}',
              style: t.small.copyWith(color: c.dangerInk),
            ),
        ],
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(17) / 17;
            final sideBySide = constraints.maxWidth >= 320 * scale;
            final toggle = BigButton(
              label: engine.running ? copy.pauseGuidance : copy.startGuidance,
              icon: engine.running
                  ? Icons.pause_rounded
                  : Icons.play_arrow_rounded,
              tone: engine.running ? ButtonTone.neutral : ButtonTone.primary,
              height: 52,
              onPressed: _busy
                  ? null
                  : engine.running
                  ? engine.pause
                  : engine.start,
            );
            final look = LookAheadButton(
              engine: engine,
              enabled: !_busy,
              height: 52,
            );
            if (!sideBySide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [toggle, const SizedBox(height: 10), look],
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: toggle),
                  const SizedBox(width: 10),
                  Expanded(child: look),
                ],
              ),
            );
          },
        ),
        if (hasBenchmark) ...[
          const SizedBox(height: 10),
          BigButton(
            label: _busy ? copy.benchmarkRunning : copy.runBenchmark,
            height: 52,
            onPressed: _busy ? null : _benchmark,
          ),
        ],
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: LinearProgressIndicator(),
          ),
        if (_report case final report?) ...[
          const SizedBox(height: 12),
          DecoratedBox(
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.outline),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: SelectableText(report, style: t.small),
            ),
          ),
          const SizedBox(height: 10),
          BigButton(
            label: copy.copyReport,
            height: 52,
            onPressed: () => Clipboard.setData(ClipboardData(text: report)),
          ),
        ],
      ],
    );
  }
}
