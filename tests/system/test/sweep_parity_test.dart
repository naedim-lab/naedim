import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/perception/motion.dart';
import 'package:naedim/core/protocol/imu_sample.dart';

import 'support/repo.dart';

const _regenerate =
    'The sweep rules live in motion.dart and tools/perception/sweep.py. '
    'Make both match, then run python3 tools/perception/tests/make_fixture.py';

void main() {
  final fixture = jsonDecode(
    contract('motion/sweep_parity.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  test('Dart defaults match the thresholds the contract was made with', () {
    final want = (fixture['config'] as Map<String, dynamic>);
    final got = const SweepConfig().toJson();
    expect(got.keys.toSet(), want.keys.toSet(), reason: _regenerate);
    for (final key in want.keys) {
      expect(got[key], want[key], reason: '$key. $_regenerate');
    }
  });

  test('Python and Dart classify every sample and stroke alike', () {
    final analyzer = MotionAnalyzer();
    final states = <String>[];
    final strokes = <(int, SweepStroke)>[];
    final rows = fixture['rows'] as List;
    for (var i = 0; i < rows.length; i++) {
      final r = rows[i] as Map<String, dynamic>;
      double v(String k) => (r[k] as num).toDouble();
      final at = Duration(milliseconds: r['timestamp_ms'] as int);
      final stroke = analyzer.add(
        ImuSample(
          seq: r['seq'] as int,
          pitchDeg: v('pitch_deg'),
          rollDeg: v('roll_deg'),
          headingDeg: v('heading_deg'),
          accelG: (v('ax_g'), v('ay_g'), v('az_g')),
          gyroDps: v('gyro_dps'),
          magCalibrated: r['mag_calibrated'] as bool,
        ),
        at,
      );
      states.add(analyzer.currentAt(at).label);
      if (stroke != null) strokes.add((i, stroke));
    }
    expect(states, fixture['states'], reason: _regenerate);
    final want = fixture['strokes'] as List;
    expect(strokes.length, want.length);
    for (var i = 0; i < want.length; i++) {
      final w = want[i] as Map<String, dynamic>;
      final (index, s) = strokes[i];
      expect(index, w['sample']);
      expect(s.endedAt.inMilliseconds, w['ended_at_ms']);
      expect(s.amplitudeDeg, closeTo(w['amplitude_deg'] as num, 1e-9));
      expect(s.durationMs, closeTo(w['duration_ms'] as num, 1e-9));
      expect(s.direction, w['direction']);
      expect(s.peakAccelG, closeTo(w['peak_accel_g'] as num, 1e-9));
      expect(s.valid, w['valid']);
    }
    expect(
      analyzer.baselineDeg,
      closeTo(fixture['final_baseline_deg'] as num, 1e-9),
    );
    expect(states.toSet(), containsAll(MotionState.values.map((s) => s.name)));
  });
}
