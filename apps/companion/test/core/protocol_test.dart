import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/protocol/haptic_command.dart';
import 'package:naedim/core/protocol/imu_sample.dart';
import 'package:naedim/core/protocol/tof_frame.dart';
import 'package:naedim/core/protocol/unit_status.dart';

TofFrame _frame(int seq) => TofFrame(
  seq: seq,
  cols: 8,
  rows: 8,
  zones: Uint8List.fromList(List.generate(64, (i) => (i * 3 + seq) % 255)),
  ageMs: 14,
);

void main() {
  group('TofFrame', () {
    test('range encoding keeps 20 mm resolution and marks unknowns', () {
      expect(TofFrame.encodeRange(null), TofFrame.noTarget);
      expect(TofFrame.encodeRange(1.0), 50);
      expect(TofFrame.encodeRange(0.001), 1);
      expect(TofFrame.encodeRange(9.0), 254);

      final f = TofFrame(
        seq: 0,
        cols: 2,
        rows: 1,
        zones: Uint8List.fromList([TofFrame.invalid, 100]),
      );
      expect(f.rangeM(0, 0), isNull);
      expect(f.rangeM(0, 1), 2.0);
    });

    test('survives the 20-byte payload of an un-negotiated link', () {
      final frame = _frame(7);
      final packets = frame.encode(maxPacketLength: 20);
      expect(packets, hasLength(4));
      expect(packets.every((p) => p.length <= 20), isTrue);

      final assembler = TofAssembler();
      TofFrame? out;
      for (final p in packets) {
        out = assembler.add(p);
      }
      expect(out!.zones, frame.zones);
      expect(out.seq, 7);
      expect(out.ageMs, 14);
    });

    test('fits one packet once the MTU allows', () {
      expect(_frame(1).encode(maxPacketLength: 68), hasLength(1));
    });

    test('rows may arrive in any order', () {
      final frame = _frame(3);
      final assembler = TofAssembler();
      final packets = frame.encode(maxPacketLength: 20).reversed.toList();
      TofFrame? out;
      for (final p in packets) {
        out = assembler.add(p);
      }
      expect(out!.zones, frame.zones);
    });

    test('a lost packet drops that frame and only that frame', () {
      final assembler = TofAssembler();
      final first = _frame(1).encode(maxPacketLength: 20);
      for (final p in first.take(3)) {
        expect(assembler.add(p), isNull);
      }
      TofFrame? out;
      for (final p in _frame(2).encode(maxPacketLength: 20)) {
        out = assembler.add(p);
      }
      expect(out!.seq, 2);
      expect(assembler.framesDropped, 1);
      expect(assembler.framesCompleted, 1);
    });

    test('rows from before a pause or a reconnect never finish a frame', () {
      const ms = Duration(milliseconds: 1);
      final assembler = TofAssembler();
      final old = _frame(7).encode(maxPacketLength: 20);
      for (final p in old.take(3)) {
        expect(assembler.add(p, now: ms * 10), isNull);
      }
      // After counter wrap, a new row shares the old frame's sequence number.
      final wrapped = _frame(7 + 256 * 3).encode(maxPacketLength: 20);
      expect(assembler.add(wrapped.last, now: ms * 400), isNull);
      expect(assembler.framesDropped, 1);
      for (final p in wrapped.take(3)) {
        assembler.add(p, now: ms * 405);
      }
      expect(assembler.framesCompleted, 1);

      for (final p in old.take(2)) {
        assembler.add(p, now: ms * 500);
      }
      assembler.reset();
      TofFrame? out;
      for (final p in old.skip(2)) {
        out = assembler.add(p, now: ms * 505);
      }
      expect(out, isNull);
    });

    test('rejects malformed packets without throwing', () {
      final assembler = TofAssembler();
      expect(assembler.add([]), isNull);
      expect(assembler.add([1, 0x77, 0, 0]), isNull);
      expect(assembler.add([1, 0x77, 0, 0, 1, 2, 3, 4, 5]), isNull);
      expect(assembler.add([1, 0x77, 8, 0, ...List.filled(8, 1)]), isNull);
      expect(assembler.add([1, 0xF7, 0, 0, ...List.filled(16, 1)]), isNull);
      expect(assembler.packetsRejected, 5);
    });
  });

  test('ImuSample round-trips and rejects bad input', () {
    const s = ImuSample(
      seq: 200,
      pitchDeg: -8.25,
      rollDeg: 3.5,
      headingDeg: 359.99,
      accelG: (0.012, -0.5, 1.003),
      gyroDps: 123.4,
    );
    final d = ImuSample.decode(s.encode())!;
    expect(d.seq, 200);
    expect(d.pitchDeg, closeTo(-8.25, 0.01));
    expect(d.rollDeg, closeTo(3.5, 0.01));
    expect(d.headingDeg, closeTo(359.99, 0.01));
    expect(d.accelG.$2, closeTo(-0.5, 0.001));
    expect(d.gyroDps, closeTo(123.4, 0.05));
    expect(d.magCalibrated, isTrue);

    expect(ImuSample.decode(List.filled(15, 0)), isNull);
    final badHeading = s.encode()
      ..[6] = 0xff
      ..[7] = 0xff;
    expect(ImuSample.decode(badHeading), isNull);
    const wrap = ImuSample(
      seq: 0,
      pitchDeg: 0,
      rollDeg: 0,
      headingDeg: 360,
      accelG: (0, 0, 1),
      gyroDps: 0,
    );
    expect(ImuSample.decode(wrap.encode())!.headingDeg, 0);
  });

  test('UnitStatus round-trips and refuses other protocol versions', () {
    const s = UnitStatus(
      batteryPercent: 64,
      charging: true,
      sensorOk: true,
      imuOk: false,
      hapticOk: true,
      hapticSupervised: true,
      phoneOwnsPad: true,
      lastHapticSeq: 9,
      firmware: (1, 2, 3),
      rateHz: 15,
      uptime: Duration(seconds: 70000),
    );
    final d = UnitStatus.decode(s.encode())!;
    expect(d.batteryPercent, 64);
    expect(d.charging, isTrue);
    expect(d.imuOk, isFalse);
    expect(d.phoneOwnsPad, isTrue);
    expect(d.lastHapticSeq, 9);
    expect(d.firmwareLabel, '1.2.3');
    expect(d.uptime.inSeconds, 70000);

    expect(d.driverHealth, DriverHealth.healthy);

    final older = s.encode()..[0] = 1;
    expect(UnitStatus.decode(older), isNull);
    expect(UnitStatus.isOtherVersion(older), isTrue);
    expect(UnitStatus.isOtherVersion(s.encode()), isFalse);
    expect(UnitStatus.isOtherVersion([1, 2, 3]), isFalse);
    expect(UnitStatus.decode(s.encode()..[1] = 101), isNull);
    expect(UnitStatus.decode([1, 2, 3]), isNull);
  });

  test('unsupervised driver health is unknown', () {
    UnitStatus status({required bool supervised, required bool ok}) =>
        UnitStatus.decode(
          UnitStatus(
            batteryPercent: 50,
            charging: false,
            sensorOk: true,
            imuOk: true,
            hapticOk: ok,
            hapticSupervised: supervised,
            firmware: (0, 2, 0),
            rateHz: 15,
            uptime: Duration.zero,
          ).encode(),
        )!;
    expect(
      status(supervised: false, ok: false).driverHealth,
      DriverHealth.unknown,
    );
    expect(
      status(supervised: true, ok: false).driverHealth,
      DriverHealth.faulted,
    );
    expect(
      status(supervised: true, ok: true).driverHealth,
      DriverHealth.healthy,
    );
  });

  test('HapticAck round-trips and rejects malformed answers', () {
    final ack = HapticAck.decode(
      const HapticAck(seq: 300, accepted: true).encode(),
    )!;
    expect(ack.seq, 300 & 0xff);
    expect(ack.accepted, isTrue);
    expect(HapticAck.decode([7, 0])!.accepted, isFalse);
    expect(HapticAck.decode([7]), isNull);
    expect(HapticAck.decode([7, 2]), isNull);
  });

  test('HapticCommand round-trips and rejects unknown patterns', () {
    const c = HapticCommand(
      left: 10,
      center: 255,
      right: 0,
      pattern: HapticPattern.fastPulse,
      ttl: Duration(milliseconds: 600),
      seq: 77,
    );
    final d = HapticCommand.decode(c.encode())!;
    expect(d.sameOutput(c), isTrue);
    expect(d.ttl.inMilliseconds, 600);
    expect(d.seq, 77);
    expect(HapticCommand.decode(c.encode()..[3] = 99), isNull);
    expect(HapticCommand.decode([0, 0]), isNull);
    expect(HapticCommand.silent.isSilent, isTrue);
    expect(const HapticCommand(pattern: HapticPattern.alarm).isSilent, isTrue);
  });
}
