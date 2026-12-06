import 'dart:typed_data';

import '../model/hazard.dart';

enum HapticPattern { off, steady, slowPulse, fastPulse, alarm, tick, sos }

/// Wire format and lease rules are defined in contracts/protocol/PROTOCOL.md.
class HapticCommand {
  const HapticCommand({
    this.left = 0,
    this.center = 0,
    this.right = 0,
    this.pattern = HapticPattern.off,
    this.ttl = const Duration(milliseconds: 600),
    this.seq = 0,
  });

  static const length = 6;
  static const silent = HapticCommand();

  final int left;
  final int center;
  final int right;
  final HapticPattern pattern;
  final Duration ttl;
  final int seq;

  bool get isSilent =>
      pattern == HapticPattern.off || (left == 0 && center == 0 && right == 0);

  int intensity(Zone zone) => switch (zone) {
    Zone.left => left,
    Zone.center => center,
    Zone.right => right,
  };

  HapticCommand withSeq(int seq) => HapticCommand(
    left: left,
    center: center,
    right: right,
    pattern: pattern,
    ttl: ttl,
    seq: seq & 0xff,
  );

  bool sameOutput(HapticCommand other) =>
      left == other.left &&
      center == other.center &&
      right == other.right &&
      pattern == other.pattern;

  Uint8List encode() => Uint8List.fromList([
    left.clamp(0, 255),
    center.clamp(0, 255),
    right.clamp(0, 255),
    pattern.index,
    (ttl.inMilliseconds / 10).round().clamp(0, 255),
    seq & 0xff,
  ]);

  static HapticCommand? decode(List<int> bytes) {
    if (bytes.length != length) return null;
    if (bytes[3] >= HapticPattern.values.length) return null;
    return HapticCommand(
      left: bytes[0],
      center: bytes[1],
      right: bytes[2],
      pattern: HapticPattern.values[bytes[3]],
      ttl: Duration(milliseconds: bytes[4] * 10),
      seq: bytes[5],
    );
  }

  @override
  String toString() => 'Haptic($left/$center/$right ${pattern.name})';
}

/// An accepted ACK confirms controller receipt. Driver feedback comes through UnitStatus.
class HapticAck {
  const HapticAck({required this.seq, required this.accepted});

  static const length = 2;

  final int seq;
  final bool accepted;

  Uint8List encode() => Uint8List.fromList([seq & 0xff, accepted ? 1 : 0]);

  static HapticAck? decode(List<int> bytes) {
    if (bytes.length != length || bytes[1] > 1) return null;
    return HapticAck(seq: bytes[0], accepted: bytes[1] == 1);
  }
}
