import '../core/model/settings.dart';
import '../l10n/copy.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:universal_ble/universal_ble.dart';

import '../core/links/ble_sensor_link.dart';

class UniversalBleTransport implements BleTransport {
  @override
  Future<String?> ensureReady() async {
    try {
      await UniversalBle.requestPermissions();
    } catch (_) {
      return copyFor(AppLanguage.en).bluetoothPermission;
    }
    final availability = await UniversalBle.getBluetoothAvailabilityState();
    return switch (availability) {
      AvailabilityState.poweredOn => null,
      AvailabilityState.poweredOff => copyFor(AppLanguage.en).bluetoothOff,
      AvailabilityState.unauthorized => copyFor(
        AppLanguage.en,
      ).bluetoothPermission,
      AvailabilityState.unsupported => copyFor(
        AppLanguage.en,
      ).bluetoothUnsupported,
      _ => copyFor(AppLanguage.en).bluetoothNotReady,
    };
  }

  @override
  Future<String?> find(
    String serviceUuid, {
    required Duration timeout,
    String? deviceId,
  }) async {
    try {
      final linked = await UniversalBle.getSystemDevices(
        withServices: [serviceUuid],
        timeout: const Duration(seconds: 5),
      );
      for (final device in linked) {
        if (deviceId == null || device.deviceId == deviceId) {
          return device.deviceId;
        }
      }
    } catch (_) {}
    final found = Completer<String?>();
    final sub = UniversalBle.scanStream.listen((device) {
      if (deviceId != null && device.deviceId != deviceId) return;
      if (!found.isCompleted) found.complete(device.deviceId);
    });
    try {
      await UniversalBle.startScan(
        scanFilter: ScanFilter(withServices: [serviceUuid]),
      );
      return await found.future.timeout(timeout, onTimeout: () => null);
    } finally {
      await sub.cancel();
      try {
        await UniversalBle.stopScan();
      } catch (_) {}
    }
  }

  @override
  Future<void> connect(String deviceId) async {
    try {
      final state = await UniversalBle.getConnectionState(deviceId);
      if (state != BleConnectionState.disconnected) {
        await UniversalBle.disconnect(
          deviceId,
          timeout: const Duration(seconds: 5),
        );
      }
    } catch (_) {}
    await UniversalBle.connect(
      deviceId,
      timeout: const Duration(seconds: 15),
      // Close on engine detach so the peripheral resumes advertising for the next app session.
      platformConfig: ConnectionPlatformConfig(
        android: AndroidConnectionOptions(closeGattOnDetach: true),
      ),
    );
    await UniversalBle.discoverServices(deviceId);
  }

  @override
  Future<void> disconnect(String deviceId) => UniversalBle.disconnect(deviceId);

  @override
  Stream<bool> connection(String deviceId) =>
      UniversalBle.connectionStream(deviceId);

  @override
  Future<int> requestMtu(String deviceId, int mtu) =>
      UniversalBle.requestMtu(deviceId, mtu);

  @override
  Future<void> requestLowLatency(String deviceId) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    await UniversalBle.requestConnectionPriority(
      deviceId,
      BleConnectionPriority.highPerformance,
    );
  }

  @override
  Future<Stream<Uint8List>> subscribe(
    String deviceId,
    String service,
    String characteristic,
  ) async {
    await UniversalBle.subscribeNotifications(
      deviceId,
      service,
      characteristic,
    );
    return UniversalBle.characteristicValueStream(deviceId, characteristic);
  }

  @override
  Future<Uint8List> read(
    String deviceId,
    String service,
    String characteristic,
  ) => UniversalBle.read(deviceId, service, characteristic);
}
