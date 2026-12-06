import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/core/perception/motion.dart';
import 'package:naedim/core/protocol/haptic_command.dart';
import 'package:naedim/core/protocol/imu_sample.dart';

import '../support/fakes.dart';

class RecordingCamera extends FakeCameraLink {
  final written = <HapticCommand>[];
  @override
  Future<bool> sendHaptics(HapticCommand command) {
    written.add(command);
    return super.sendHaptics(command);
  }
}

typedef Outcome = ({
  MotionState state,
  List<String> pad,
  List<String> phone,
  List<String> speech,
});

Future<Outcome> walkInto(ImuSample Function(int seq) imu) async {
  final camera = RecordingCamera();
  final rig = Rig(
    camera: camera,
    settings: const CaneSettings(fallDetection: false),
  )..engine.start();
  // Hold orientation fixed so only motion classification changes.
  await rig.run(
    const Duration(seconds: 2),
    tofFeed: (seq) => tof(seq),
    imuFeed: imu,
  );
  await rig.run(
    const Duration(seconds: 8),
    tofFeed: (seq) => tof(seq, obstacle: true),
    imuFeed: imu,
  );
  String command(HapticCommand c) =>
      '${c.left},${c.center},${c.right},${c.pattern.name}';
  return (
    state: rig.engine.motion.state,
    pad: [for (final c in camera.written) command(c)],
    phone: [for (final c in rig.phone.played) command(c)],
    speech: [
      for (final (at, text) in rig.speech.said) '${at.inMilliseconds} $text',
    ],
  );
}

ImuSample still(int seq) => ImuSample(
  seq: seq,
  pitchDeg: -8,
  rollDeg: 0,
  headingDeg: 0,
  accelG: (0, 0, 1),
  gyroDps: 0,
);

ImuSample handled(int seq) => ImuSample(
  seq: seq,
  pitchDeg: -8,
  rollDeg: 0,
  headingDeg: 0,
  accelG: (0.3 * math.sin(seq.toDouble()), 0, 1.2),
  gyroDps: 40,
);

void main() {
  test('motion state never suppresses or raises an alert', () async {
    final stationary = await walkInto(still);
    final moving = await walkInto(handled);
    expect(stationary.state, MotionState.stationary);
    expect(moving.state, MotionState.moving);
    expect(
      stationary.pad.isNotEmpty || stationary.phone.isNotEmpty,
      isTrue,
      reason: 'the obstacle must reach a vibrator for this test to mean much',
    );
    expect(stationary.speech, isNotEmpty);
    const why =
        'Alerts must not depend on MotionState; motion may only start a '
        'look-ahead.';
    expect(moving.pad, stationary.pad, reason: why);
    expect(moving.phone, stationary.phone, reason: why);
    expect(moving.speech, stationary.speech, reason: why);
  });
}
