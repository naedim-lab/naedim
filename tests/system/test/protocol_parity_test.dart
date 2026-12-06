import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/protocol/haptic_command.dart';
import 'package:naedim/core/protocol/imu_sample.dart';
import 'package:naedim/core/protocol/tof_frame.dart';
import 'package:naedim/core/protocol/unit_status.dart';
import 'package:naedim/core/perception/geometry.dart';
import 'package:naedim/core/perception/tof_analyzer.dart';

import 'support/repo.dart';

void main() {
  final fixture = jsonDecode(
    contract('protocol/wire_fixtures.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  List<int> packet(String name) => (fixture[name] as List).cast<int>();

  test('phone reassembles actual C++ ToF packets at default BLE MTU', () {
    final packets = (fixture['tof'] as List)
        .map((p) => (p as List).cast<int>())
        .toList();
    final assembler = TofAssembler();
    TofFrame? result;
    for (final p in packets.reversed) {
      expect(p.length, 20);
      result = assembler.add(p) ?? result;
    }
    expect(result, isNotNull);
    expect(result!.seq, 42);
    expect(result.cols, 8);
    expect(result.rows, 8);
    expect(result.ageMs, 10);
    expect(result.rangeM(0, 0), isNull);
    expect(result.rangeM(0, 1), isNull);
    expect(result.rangeM(0, 2), closeTo(1.04, 0.001));
    expect(result.encode(maxPacketLength: 20), packets);
  });

  test('phone decodes and re-encodes actual C++ fused IMU bytes', () {
    final sample = ImuSample.decode(packet('imu'))!;
    expect(sample.seq, 42);
    expect(sample.pitchDeg, -8);
    expect(sample.rollDeg, 1.25);
    expect(sample.headingDeg, 123.45);
    expect(sample.accelG, (-0.1, 0.2, 1.0));
    expect(sample.gyroDps, 12.3);
    expect(sample.magCalibrated, isTrue);
    expect(sample.encode(), packet('imu'));
  });

  test('phone and firmware agree on haptic pattern, TTL and sequence', () {
    final command = HapticCommand.decode(packet('haptic'))!;
    expect(command.left, 10);
    expect(command.center, 20);
    expect(command.right, 30);
    expect(command.pattern, HapticPattern.fastPulse);
    expect(command.ttl.inMilliseconds, 600);
    expect(command.seq, 200);
    expect(command.encode(), packet('haptic'));
  });

  test('phone and firmware agree on health flags and uptime', () {
    final status = UnitStatus.decode(packet('status'))!;
    expect(status.batteryKnown, isTrue);
    expect(status.batteryPercent, 84);
    expect(status.sensorOk, isTrue);
    expect(status.imuOk, isTrue);
    expect(status.hapticOk, isFalse);
    expect(status.driverHealth, DriverHealth.unknown);
    expect(status.phoneOwnsPad, isTrue);
    expect(status.firmware, (0, 2, 0));
    expect(status.uptime.inSeconds, 12345);
    expect(status.encode(), packet('status'));
  });

  test('phone decodes the actual C++ command acknowledgement', () {
    final command = HapticCommand.decode(packet('haptic'))!;
    final ack = HapticAck.decode(packet('ack'))!;
    expect(ack.seq, command.seq);
    expect(ack.accepted, isTrue);
    expect(ack.encode(), packet('ack'));
  });

  test('absent battery gauge stays unknown and health still decodes', () {
    final bytes = packet('status')..[1] = 255;
    final status = UnitStatus.decode(bytes)!;
    expect(status.batteryKnown, isFalse);
    expect(status.sensorOk, isTrue);
    expect(status.encode(), bytes);
    for (final bad in [101, 150, 254]) {
      expect(UnitStatus.decode(packet('status')..[1] = bad), isNull);
    }
  });

  test('phone recognizes floor packets under physical VL53L5CX optics', () {
    final assembler = TofAssembler();
    TofFrame? frame;
    for (final p in fixture['groundTof'] as List) {
      frame = assembler.add((p as List).cast<int>()) ?? frame;
    }
    const analyzer = TofAnalyzer(
      geometry: CaneGeometry(tofHFovDeg: 45, tofVFovDeg: 45),
    );
    final analysis = analyzer.analyze(frame!, pitchDeg: -8);
    expect(analysis.groundSeen, isTrue);
    expect(analysis.observations, isEmpty);
    expect(analysis.cells, contains(CellKind.ground));
  });
}
