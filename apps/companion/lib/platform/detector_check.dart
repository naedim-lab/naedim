import 'dart:io';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/model/settings.dart';
import 'tflite_detector.dart';

/// On debug Android builds, place a JPEG at files/detector-check.jpg with adb and run-as.
/// Startup writes the results to files/detector-benchmark.json.
Future<void> runDetectorCheck() async {
  if (!kDebugMode || !Platform.isAndroid) return;
  final file = File('/data/data/dev.naedim.naedim/files/detector-check.jpg');
  if (!await file.exists()) return;
  final jpeg = await file.readAsBytes();
  final reports = [
    for (final model in VisionModel.values) await _check(model, jpeg),
  ];
  await File('${file.parent.path}/detector-benchmark.json')
      .writeAsString(const JsonEncoder.withIndent('  ').convert(reports));
}

Future<Map<String, Object?>> _check(VisionModel model, Uint8List jpeg) async {
  final detector = TfliteDetector(model: model);
  try {
    final watch = Stopwatch()..start();
    final first = await detector.detect(jpeg);
    final cold = watch.elapsedMilliseconds;
    for (var i = 0; i < 3; i++) {
      await detector.detect(jpeg);
    }
    final timings = <double>[];
    for (var i = 0; i < 25; i++) {
      watch.reset();
      await detector.detect(jpeg);
      timings.add(watch.elapsedMicroseconds / 1000);
    }
    timings.sort();
    double percentile(double p) => timings[(p * timings.length).ceil() - 1];
    final report = {
      'model': model.filename,
      'mode': 'debug',
      'operating_system': Platform.operatingSystemVersion,
      'jpeg_bytes': jpeg.length,
      'cold_ms': cold,
      'warmup_runs': 3,
      'measured_runs': timings.length,
      'p50_ms': percentile(.5),
      'p95_ms': percentile(.95),
      'max_ms': timings.last,
      'scope': 'same-image JPEG-to-detections; excludes camera/radio/haptics',
      'note': 'Not a sustained thermal or accuracy benchmark',
    };
    final found = [
      for (final d in first)
        if (d.score >= 0.35)
          '${d.label} ${d.score.toStringAsFixed(2)} '
              '${d.modelDistanceM?.toStringAsFixed(1)} m',
    ];
    debugPrint('DETECTOR_CHECK ok ${jsonEncode(report)} $found');
    return report;
  } catch (e) {
    debugPrint('DETECTOR_CHECK ${model.name} failed: $e');
    return {'model': model.filename, 'failed': '$e'};
  } finally {
    await detector.dispose();
  }
}
