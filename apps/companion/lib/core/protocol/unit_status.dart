import 'dart:typed_data';

enum DriverHealth { unknown, healthy, faulted }

/// Wire format is defined in contracts/protocol/PROTOCOL.md.
class UnitStatus {
  const UnitStatus({
    required this.batteryPercent,
    required this.charging,
    required this.sensorOk,
    required this.imuOk,
    required this.hapticOk,
    required this.firmware,
    required this.rateHz,
    required this.uptime,
    this.hapticSupervised = false,
    this.phoneOwnsPad = false,
    this.lastHapticSeq = 0,
  });

  static const length = 12;

  static const protocolVersion = 3;

  static bool isOtherVersion(List<int> bytes) =>
      bytes.length == length && bytes[0] != protocolVersion;

  final int batteryPercent;

  bool get batteryKnown => batteryPercent >= 0 && batteryPercent <= 100;
  final bool charging;
  final bool sensorOk;
  final bool imuOk;
  final bool hapticOk;

  final bool hapticSupervised;

  DriverHealth get driverHealth => !hapticSupervised
      ? DriverHealth.unknown
      : hapticOk
      ? DriverHealth.healthy
      : DriverHealth.faulted;
  final (int, int, int) firmware;
  final int rateHz;
  final Duration uptime;

  final bool phoneOwnsPad;
  final int lastHapticSeq;

  String get firmwareLabel {
    final (a, b, c) = firmware;
    return '$a.$b.$c';
  }

  Uint8List encode() {
    final (major, minor, patch) = firmware;
    final out = ByteData(length)
      ..setUint8(0, protocolVersion)
      ..setUint8(1, batteryKnown ? batteryPercent : 255)
      ..setUint8(
        2,
        (charging ? 1 : 0) |
            (sensorOk ? 2 : 0) |
            (imuOk ? 4 : 0) |
            (hapticOk ? 8 : 0) |
            (phoneOwnsPad ? 16 : 0) |
            (hapticSupervised ? 32 : 0),
      )
      ..setUint8(3, major)
      ..setUint8(4, minor)
      ..setUint8(5, patch)
      ..setUint8(6, rateHz.clamp(0, 255))
      ..setUint8(7, lastHapticSeq & 0xff)
      ..setUint32(8, uptime.inSeconds, Endian.little);
    return out.buffer.asUint8List();
  }

  static UnitStatus? decode(List<int> bytes) {
    if (bytes.length != length) return null;
    if (bytes[0] != protocolVersion || (bytes[1] > 100 && bytes[1] != 255)) {
      return null;
    }
    final d = ByteData.sublistView(Uint8List.fromList(bytes));
    final flags = bytes[2];
    return UnitStatus(
      batteryPercent: bytes[1],
      charging: flags & 1 != 0,
      sensorOk: flags & 2 != 0,
      imuOk: flags & 4 != 0,
      hapticOk: flags & 8 != 0,
      phoneOwnsPad: flags & 16 != 0,
      hapticSupervised: flags & 32 != 0,
      firmware: (bytes[3], bytes[4], bytes[5]),
      rateHz: bytes[6],
      lastHapticSeq: bytes[7],
      uptime: Duration(seconds: d.getUint32(8, Endian.little)),
    );
  }
}
