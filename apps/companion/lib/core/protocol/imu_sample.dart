import 'dart:math' as math;
import 'dart:typed_data';

class ImuSample {
  const ImuSample({
    required this.seq,
    required this.pitchDeg,
    required this.rollDeg,
    required this.headingDeg,
    required this.accelG,
    required this.gyroDps,
    this.magCalibrated = true,
  });

  static const length = 16;

  final int seq;
  final double pitchDeg;
  final double rollDeg;
  final double headingDeg;

  final (double, double, double) accelG;
  final double gyroDps;
  final bool magCalibrated;

  double get accelMagnitudeG {
    final (x, y, z) = accelG;
    return math.sqrt(x * x + y * y + z * z);
  }

  Uint8List encode() {
    int i16(double v) => v.round().clamp(-32768, 32767);
    final (ax, ay, az) = accelG;
    final out = ByteData(length)
      ..setUint8(0, seq & 0xff)
      ..setUint8(1, magCalibrated ? 1 : 0)
      ..setInt16(2, i16(pitchDeg * 100), Endian.little)
      ..setInt16(4, i16(rollDeg * 100), Endian.little)
      ..setUint16(6, ((headingDeg % 360) * 100).round() % 36000, Endian.little)
      ..setInt16(8, i16(ax * 1000), Endian.little)
      ..setInt16(10, i16(ay * 1000), Endian.little)
      ..setInt16(12, i16(az * 1000), Endian.little)
      ..setUint16(14, (gyroDps * 10).round().clamp(0, 65535), Endian.little);
    return out.buffer.asUint8List();
  }

  static ImuSample? decode(List<int> bytes) {
    if (bytes.length != length) return null;
    final d = ByteData.sublistView(Uint8List.fromList(bytes));
    final heading = d.getUint16(6, Endian.little);
    if (heading >= 36000) return null;
    return ImuSample(
      seq: d.getUint8(0),
      magCalibrated: d.getUint8(1) & 1 == 1,
      pitchDeg: d.getInt16(2, Endian.little) / 100,
      rollDeg: d.getInt16(4, Endian.little) / 100,
      headingDeg: heading / 100,
      accelG: (
        d.getInt16(8, Endian.little) / 1000,
        d.getInt16(10, Endian.little) / 1000,
        d.getInt16(12, Endian.little) / 1000,
      ),
      gyroDps: d.getUint16(14, Endian.little) / 10,
    );
  }
}
