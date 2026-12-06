import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/protocol/haptic_command.dart';
import 'package:naedim/core/protocol/imu_sample.dart';
import 'package:naedim/core/protocol/unit_status.dart';
import 'package:naedim/platform/telemetry_recorder.dart';

import 'support/repo.dart';

String source(String path) => File('${repoRoot.path}/$path').readAsStringSync();

int number(String text, RegExp pattern, String where) {
  final match = pattern.firstMatch(text);
  if (match == null) fail('$where: no match for ${pattern.pattern}');
  return int.parse(match[1]!);
}

void main() {
  final protocol = contract('protocol/PROTOCOL.md').readAsStringSync();
  final wire = jsonDecode(
    contract('protocol/wire_fixtures.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  test('every reader and the protocol text name the same version', () {
    const fix =
        'A wire change an older app would misread bumps the version in '
        'CaneProtocol.h, unit_status.dart, capture.py and PROTOCOL.md together.';
    final dart = UnitStatus.protocolVersion;
    final versions = {
      'firmware/libraries/Naedim/src/CaneProtocol.h': number(
        source('firmware/libraries/Naedim/src/CaneProtocol.h'),
        RegExp(r'kProtocolVersion = (\d+);'),
        'CaneProtocol.h',
      ),
      'tools/perception/capture.py': number(
        source('tools/perception/capture.py'),
        RegExp(r'^PROTOCOL_VERSION = (\d+)$', multiLine: true),
        'capture.py',
      ),
      'PROTOCOL.md heading': number(
        protocol,
        RegExp(r'^Protocol version (\d+),', multiLine: true),
        'PROTOCOL.md',
      ),
      'PROTOCOL.md status table': number(
        protocol,
        RegExp(r'^\| 0 \| Protocol version, (\d+) \|', multiLine: true),
        'PROTOCOL.md',
      ),
      'wire_fixtures.json status': (wire['status'] as List).first as int,
    };
    for (final MapEntry(:key, :value) in versions.entries) {
      expect(value, dart, reason: '$key disagrees with Dart. $fix');
    }
  });

  test('the protocol text gives the packet sizes the codecs use', () {
    const fix = 'Update the tables in contracts/protocol/PROTOCOL.md.';
    int ble(String name) => number(
      protocol,
      RegExp('^\\| \\d \\| $name \\| [^|]+ \\| (\\d+) bytes', multiLine: true),
      'PROTOCOL.md BLE table',
    );
    int usb(String name) => number(
      protocol,
      RegExp('^\\| 0x0\\d \\| $name, (\\d+) bytes', multiLine: true),
      'PROTOCOL.md USB table',
    );
    expect(ble('IMU'), ImuSample.length, reason: fix);
    expect(usb('IMU'), ImuSample.length, reason: fix);
    expect(ble('Status'), UnitStatus.length, reason: fix);
    expect(usb('Status'), UnitStatus.length, reason: fix);
    expect(
      number(
        protocol,
        RegExp(r'^\| 0x10 \| Haptic, (\d+) bytes', multiLine: true),
        'PROTOCOL.md USB table',
      ),
      HapticCommand.length,
      reason: fix,
    );
    for (final name in ['imu', 'status', 'haptic']) {
      final length = (wire[name] as List).length;
      expect(length, lessThanOrEqualTo(20), reason: '$name exceeds a packet');
    }
  });

  test('sweep.py loads phone telemetry once its rows are labelled', () {
    // Relabel the phone's live rows before replay, as in tools/perception/README.md.
    const row = {
      'participant_id': 'live',
      'session_id': '1',
      'timestamp_ms': '40',
      'seq': '7',
      'ax_g': '0.0',
      'ay_g': '-0.1',
      'az_g': '1.0',
      'gyro_dps': '12.5',
      'pitch_deg': '-8.0',
      'roll_deg': '0.0',
      'heading_deg': '123.4',
      'mag_calibrated': '0',
      'label': 'sweeping',
    };
    final columns = TelemetryRecorder.imuColumns;
    final csv = File('${Directory.systemTemp.createTempSync().path}/cut.csv')
      ..writeAsStringSync(
        '${columns.join(',')}\n${columns.map((c) => row[c]).join(',')}\n',
      );
    final result = Process.runSync('python3', [
      '-c',
      'import sys; sys.path.insert(0, "tools/perception"); import sweep; '
          'print(sum(map(len, sweep.load_sessions(sys.argv[1]).values())))',
      csv.path,
    ], workingDirectory: repoRoot.path);
    expect(result.stderr, isEmpty);
    expect((result.stdout as String).trim(), '1');
  });
}
