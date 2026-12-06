import 'dart:async';

import 'package:vibration/vibration.dart';

import '../core/protocol/haptic_command.dart';
import '../core/services/outputs.dart';

class PhoneVibration implements PhoneHaptics {
  HapticPattern? _playing;

  @override
  void play(HapticCommand command) {
    if (command.pattern == _playing) return;
    _playing = command.pattern;
    final pattern = switch (command.pattern) {
      HapticPattern.off => null,
      HapticPattern.tick => const [0, 60],
      HapticPattern.steady => const [0, 1000],
      HapticPattern.slowPulse => const [0, 250, 350],
      HapticPattern.fastPulse => const [0, 150, 100],
      HapticPattern.alarm => const [0, 60, 40],
      HapticPattern.sos => const [
        0, 100, 100, 100, 100, 100, 250, //
        300, 100, 300, 100, 300, 250,
        100, 100, 100, 100, 100, 700,
      ],
    };
    if (pattern == null) {
      stop();
      return;
    }
    final once = command.pattern == HapticPattern.tick;
    unawaited(
      Vibration.vibrate(
        pattern: pattern,
        repeat: once ? -1 : 0,
      ).catchError((Object _) {}),
    );
  }

  @override
  void stop() {
    if (_playing == null) return;
    _playing = null;
    unawaited(Vibration.cancel().catchError((Object _) {}));
  }
}
