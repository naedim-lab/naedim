import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/app/controller.dart';
import 'package:naedim/core/model/pairing.dart';
import 'package:naedim/core/model/settings.dart';

import '../support/fakes.dart';

const _password = 'correct-horse-9';

class CountingSensor extends FakeSensorLink {
  final calls = <String>[];
  @override
  Future<void> connect() async => calls.add('connect');
  @override
  Future<void> disconnect() async => calls.add('disconnect');
}

class CountingCamera extends FakeCameraLink {
  final calls = <String>[];
  @override
  Future<void> connect() async => calls.add('connect');
  @override
  Future<void> disconnect() async => calls.add('disconnect');
}

void main() {
  group('CanePairing', () {
    test('says what is missing in words, and nothing when usable', () {
      expect(const CanePairing().hasCamera, isFalse);
      expect(const CanePairing().cameraProblem, contains('name and password'));
      expect(
        const CanePairing(cameraPassphrase: _password).cameraProblem,
        contains('Wi-Fi name'),
      );
      expect(
        const CanePairing(
          cameraSsid: 'Naedim-Camera-7F3A',
          cameraPassphrase: _password,
        ).cameraProblem,
        isNull,
      );
    });

    test('refuses a password the firmware would not start with', () {
      CanePairing with_(String pass) =>
          CanePairing(cameraSsid: 'Naedim-Camera', cameraPassphrase: pass);
      expect(with_('naedim').hasCamera, isFalse);
      expect(with_('a' * 11).hasCamera, isFalse);
      expect(with_('a' * 12).hasCamera, isTrue);
      expect(with_('a' * 63).hasCamera, isTrue);
      expect(with_('a' * 64).hasCamera, isFalse);
      // Android requires printable ASCII. These 24 Korean characters occupy 72 UTF-8 bytes.
      expect(with_('가' * 24).hasCamera, isFalse);
      expect(with_('가' * 24).cameraProblem, contains('English letters'));
      expect(with_('correct horse\t9').hasCamera, isFalse);
      expect(with_('pässwörd-1234').hasCamera, isFalse);
      expect(with_(' ~!@#\$%^&*()_+{}|:"<>?').hasCamera, isTrue);
      expect(
        CanePairing(
          cameraSsid: 'x' * 33,
          cameraPassphrase: _password,
        ).hasCamera,
        isFalse,
      );
    });

    test('a setup code round-trips, including awkward characters', () {
      const pairing = CanePairing(
        cameraSsid: 'Cane Camera & Co',
        cameraPassphrase: 'p@ss=word&more #1',
      );
      expect(pairing.setupCode, startsWith('naedim://pair?'));
      expect(CanePairing.parseSetupCode(' ${pairing.setupCode}\n'), pairing);
    });

    test('rejects incomplete, foreign, and newer setup codes', () {
      for (final code in [
        '',
        'not a code',
        'https://pair?v=1&ssid=Cane&pass=$_password',
        'naedim://other?v=1&ssid=Cane&pass=$_password',
        'naedim://pair?v=2&ssid=Cane&pass=$_password',
        'naedim://pair?v=1&ssid=Cane',
        'naedim://pair?v=1&ssid=Cane&pass=short',
        'naedim://pair?v=1&ssid=%E0%A4%A&pass=$_password',
      ]) {
        expect(CanePairing.parseSetupCode(code), isNull, reason: code);
      }
    });

    test('survives a missing or corrupt saved blob', () {
      expect(CanePairing.fromJson(const {}), const CanePairing());
      expect(
        CanePairing.fromJson(const {
          'cameraSsid': 7,
          'cameraPassphrase': null,
          'sensorDeviceId': '',
        }),
        const CanePairing(),
      );
      const saved = CanePairing(
        cameraSsid: 'Naedim-Camera',
        cameraPassphrase: _password,
        sensorDeviceId: 'AA:BB',
      );
      expect(CanePairing.fromJson(saved.toJson()), saved);
    });
  });

  group('AppController pairing', () {
    late CountingSensor sensor;
    late CountingCamera camera;
    late MemoryPairingStore store;
    late PairingAccess seen;

    AppController make([CanePairing pairing = const CanePairing()]) {
      sensor = CountingSensor();
      camera = CountingCamera();
      store = MemoryPairingStore(pairing);
      final c = AppController(
        store: MemorySettingsStore(),
        services: Services(
          pairingStore: store,
          sensorLink: (access) {
            seen = access;
            return sensor;
          },
          cameraLink: (_) => camera,
        ),
        settings: const CaneSettings(demoMode: false),
        pairing: pairing,
        autoTick: false,
      );
      addTearDown(c.dispose);
      return c;
    }

    test('remembers the first sensor connection without restarting', () async {
      final c = make();
      expect(sensor.calls, ['connect']);
      seen.bindSensor('AA:BB');
      expect(c.pairing.sensorDeviceId, 'AA:BB');
      expect(store.value.sensorDeviceId, 'AA:BB');
      expect(seen.pairing.sensorDeviceId, 'AA:BB');
      await Future<void>.delayed(Duration.zero);
      expect(sensor.calls, ['connect']);
    });

    test('forgetting the sensor unit restarts only its link', () async {
      final c = make(const CanePairing(sensorDeviceId: 'AA:BB'));
      c.updatePairing((p) => p.withSensor(null));
      await Future<void>.delayed(Duration.zero);
      expect(store.value.sensorDeviceId, isNull);
      expect(sensor.calls, ['connect', 'disconnect', 'connect']);
      expect(camera.calls, ['connect']);
    });

    test('new camera Wi-Fi details are saved and tried at once', () async {
      final c = make(const CanePairing(sensorDeviceId: 'AA:BB'));
      c.updatePairing(
        (p) => p.copyWith(
          cameraSsid: 'Naedim-Camera',
          cameraPassphrase: _password,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(store.value.cameraSsid, 'Naedim-Camera');
      expect(store.value.sensorDeviceId, 'AA:BB');
      expect(camera.calls, ['connect', 'disconnect', 'connect']);
      expect(sensor.calls, ['connect']);

      c.updatePairing((p) => p.copyWith(cameraSsid: 'Naedim-Camera'));
      await Future<void>.delayed(Duration.zero);
      expect(camera.calls, hasLength(3));
    });
  });
}
