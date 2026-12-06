import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/perception/motion.dart';
import 'package:naedim/core/protocol/imu_sample.dart';

ImuSample sample(
  int seq, {
  double heading = 0,
  double accel = 1,
  double gyro = 1,
  bool calibrated = false,
}) => ImuSample(
  seq: seq & 255,
  pitchDeg: -8,
  rollDeg: 0,
  headingDeg: heading % 360,
  accelG: (0, 0, accel),
  gyroDps: gyro,
  magCalibrated: calibrated,
);

class Feed {
  Feed(this.analyzer);
  final MotionAnalyzer analyzer;
  int seq = 0;
  int ms = 0;
  double heading = 350;

  void sweep(int strokes, double width, int strokeMs, {double driftDps = 0}) {
    final centre = heading;
    final n = strokes * strokeMs ~/ 40;
    for (var i = 1; i <= n; i++) {
      final phase = math.pi * i * 40 / strokeMs;
      heading =
          centre +
          driftDps * i * 0.04 -
          width / 2 * math.cos(phase) +
          width / 2;
      analyzer.add(sample(seq++, heading: heading, gyro: 60), now);
      ms += 40;
    }
  }

  void still(int samples) {
    for (var i = 0; i < samples; i++) {
      analyzer.add(sample(seq++, heading: heading), now);
      ms += 40;
    }
  }

  Duration get now => Duration(milliseconds: ms);
  MotionState get state =>
      analyzer.currentAt(now - const Duration(milliseconds: 40)).state;
}

void main() {
  test('usual sweeps, wider sweeps, then usual again', () {
    final feed = Feed(MotionAnalyzer());
    feed.sweep(16, 45, 600, driftDps: 6);
    expect(feed.state, MotionState.sweeping);
    final estimate = feed.analyzer.currentAt(feed.now);
    expect(estimate.cycleDeg, closeTo(45, 1));
    expect(estimate.baselineDeg, closeTo(45, 4));
    expect(estimate.uncertain, isFalse);
    feed.sweep(10, 95, 900);
    expect(feed.state, MotionState.wideSweeping);
    expect(feed.analyzer.currentAt(feed.now).uncertain, isTrue);
    feed.sweep(6, 45, 600);
    expect(feed.state, MotionState.sweeping);
  });

  test('wide is relative to the user, absolute before a baseline', () {
    final habitual = Feed(MotionAnalyzer())..sweep(20, 70, 700);
    expect(habitual.state, MotionState.sweeping);
    expect(habitual.analyzer.baselineDeg, closeTo(70, 0.5));
    final fresh = Feed(MotionAnalyzer())..sweep(6, 120, 1000);
    expect(fresh.state, MotionState.wideSweeping);
  });

  test('stillness, staleness, gaps and invalid samples', () {
    final feed = Feed(MotionAnalyzer());
    feed.still(24);
    expect(feed.state, MotionState.unknown);
    feed.still(1);
    expect(feed.state, MotionState.stationary);
    expect(
      feed.analyzer.currentAt(feed.now + const Duration(seconds: 1)).state,
      MotionState.unknown,
    );
    feed.sweep(12, 45, 600);
    expect(feed.state, MotionState.sweeping);
    feed.seq++; // Drop one packet.
    feed.sweep(2, 45, 600);
    expect(feed.state, MotionState.sweeping);
    expect(feed.analyzer.breaks, 0);
    feed.ms += 410; // Delay delivery without dropping a packet.
    feed.sweep(2, 45, 600);
    expect(feed.state, MotionState.sweeping);
    expect(feed.analyzer.breaks, 0);
    final baseline = feed.analyzer.baselineDeg;
    feed.seq += 2; // Drop two consecutive packets.
    feed.sweep(1, 45, 600);
    expect(feed.state, MotionState.unknown);
    expect(feed.analyzer.breaks, 1);
    expect(feed.analyzer.baselineDeg, baseline);
    feed.analyzer.add(sample(feed.seq++, heading: double.nan), feed.now);
    expect(feed.analyzer.currentAt(feed.now).state, MotionState.unknown);
    feed.analyzer.reset();
    expect(feed.analyzer.baselineDeg, isNull);
  });

  test('receipt batches keep their samples and stroke widths', () {
    final analyzer = MotionAnalyzer();
    for (var i = 0; i < 100; i++) {
      analyzer.add(sample(i), Duration.zero);
    }
    expect(analyzer.currentAt(Duration.zero).state, MotionState.stationary);
    final feed = Feed(MotionAnalyzer());
    final batched = <(ImuSample, Duration)>[];
    final centre = feed.heading;
    for (var i = 1; i <= 10 * 15; i++) {
      final h = centre - 22.5 * math.cos(math.pi * i / 15) + 22.5;
      batched.add((
        sample(i, heading: h, gyro: 60),
        Duration(milliseconds: i * 40 - (i * 40) % 120),
      ));
    }
    for (final (s, at) in batched) {
      feed.analyzer.add(s, at);
    }
    final strokes = feed.analyzer.strokes;
    expect(strokes, isNotEmpty);
    expect(strokes.every((s) => (s.amplitudeDeg - 45).abs() < 1), isTrue);
    expect(
      feed.analyzer.currentAt(batched.last.$2).state,
      MotionState.sweeping,
    );
  });

  test('switching heading sources restarts motion tracking', () {
    final feed = Feed(MotionAnalyzer())..sweep(8, 45, 600);
    expect(feed.state, MotionState.sweeping);
    feed.analyzer.add(
      sample(feed.seq++, heading: feed.heading, gyro: 60, calibrated: true),
      feed.now,
    );
    expect(feed.analyzer.currentAt(feed.now).state, MotionState.unknown);
  });
}
