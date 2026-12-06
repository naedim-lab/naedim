import 'dart:typed_data';

/// Both no-target and invalid readings mean unknown. See contracts/protocol/PROTOCOL.md for the wire format.
class TofFrame {
  TofFrame({
    required this.seq,
    required this.cols,
    required this.rows,
    required this.zones,
    this.ageMs = 0,
  }) : assert(zones.length == cols * rows);

  static const headerLength = 4;
  static const maxSide = 8;
  static const mmPerUnit = 20;
  static const noTarget = 0;
  static const invalid = 255;

  final int seq;
  final int cols;
  final int rows;

  final Uint8List zones;
  final int ageMs;

  double? rangeM(int row, int col) {
    final v = zones[row * cols + col];
    return v == noTarget || v == invalid ? null : v * mmPerUnit / 1000;
  }

  static int encodeRange(double? metres) {
    if (metres == null) return noTarget;
    return (metres * 1000 / mmPerUnit).round().clamp(1, 254);
  }

  List<Uint8List> encode({int maxPacketLength = 244}) {
    final rowsPerPacket = ((maxPacketLength - headerLength) ~/ cols).clamp(
      1,
      rows,
    );
    return [
      for (var first = 0; first < rows; first += rowsPerPacket)
        Uint8List.fromList([
          seq & 0xff,
          ((cols - 1) << 4) | (rows - 1),
          first,
          ageMs.clamp(0, 255),
          ...zones.sublist(
            first * cols,
            (first + rowsPerPacket).clamp(0, rows) * cols,
          ),
        ]),
    ];
  }
}

class TofAssembler {
  static const partialTimeout = Duration(milliseconds: 250);

  int? _seq;
  int _cols = 0;
  int _rows = 0;
  int _age = 0;
  Uint8List _zones = Uint8List(0);
  int _rowMask = 0;
  Duration? _startedAt;

  int framesCompleted = 0;
  int framesDropped = 0;
  int packetsRejected = 0;

  void reset() {
    if (_seq != null && _rowMask != 0) framesDropped++;
    _seq = null;
    _rowMask = 0;
    _startedAt = null;
  }

  TofFrame? add(List<int> packet, {Duration? now}) {
    final started = _startedAt;
    if (now != null && started != null && now - started > partialTimeout) {
      reset();
    }
    const h = TofFrame.headerLength;
    if (packet.length <= h) return _reject();
    final cols = (packet[1] >> 4) + 1;
    final rows = (packet[1] & 0x0f) + 1;
    final first = packet[2];
    final body = packet.length - h;
    if (cols > TofFrame.maxSide || rows > TofFrame.maxSide) return _reject();
    if (body % cols != 0) return _reject();
    final count = body ~/ cols;
    if (first + count > rows) return _reject();

    final seq = packet[0];
    if (seq != _seq || cols != _cols || rows != _rows) {
      if (_seq != null && _rowMask != 0) framesDropped++;
      _seq = seq;
      _cols = cols;
      _rows = rows;
      _zones = Uint8List(cols * rows);
      _rowMask = 0;
      _age = 0;
      _startedAt = now;
    }
    _zones.setRange(first * cols, (first + count) * cols, packet, h);
    for (var r = first; r < first + count; r++) {
      _rowMask |= 1 << r;
    }
    if (packet[3] > _age) _age = packet[3];
    if (_rowMask != (1 << rows) - 1) return null;

    final frame = TofFrame(
      seq: seq,
      cols: cols,
      rows: rows,
      zones: _zones,
      ageMs: _age,
    );
    _seq = null;
    _rowMask = 0;
    _startedAt = null;
    framesCompleted++;
    return frame;
  }

  Null _reject() {
    packetsRejected++;
    return null;
  }
}
