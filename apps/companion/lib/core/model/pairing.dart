import 'settings.dart';
import '../../l10n/copy.dart';

import 'dart:convert';

import 'package:flutter/foundation.dart';

@immutable
class CanePairing {
  const CanePairing({
    this.cameraSsid = '',
    this.cameraPassphrase = '',
    this.sensorDeviceId,
  });

  final String cameraSsid;
  final String cameraPassphrase;

  final String? sensorDeviceId;

  /// The minimum matches the camera firmware's WPA2 passphrase check.
  static const minPassphrase = 12;
  static const maxPassphrase = 63;
  static const maxSsidBytes = 32;

  bool get hasCamera => cameraProblem == null;

  String? get cameraProblem {
    final ssid = cameraSsid.trim();
    if (ssid.isEmpty && cameraPassphrase.isEmpty) {
      return copyFor(AppLanguage.en).pairingBoth;
    }
    if (ssid.isEmpty) return copyFor(AppLanguage.en).pairingName;
    if (utf8.encode(ssid).length > maxSsidBytes) {
      return copyFor(AppLanguage.en).pairingNameLong;
    }
    if (!isPrintableAscii(cameraPassphrase)) {
      return copyFor(AppLanguage.en).pairingPasswordCharacters;
    }
    final length = cameraPassphrase.length;
    if (length < minPassphrase || length > maxPassphrase) {
      return copyFor(AppLanguage.en).pairingPasswordLength;
    }
    return null;
  }

  static bool isPrintableAscii(String text) =>
      text.codeUnits.every((unit) => unit >= 0x20 && unit <= 0x7e);

  CanePairing copyWith({String? cameraSsid, String? cameraPassphrase}) =>
      CanePairing(
        cameraSsid: cameraSsid ?? this.cameraSsid,
        cameraPassphrase: cameraPassphrase ?? this.cameraPassphrase,
        sensorDeviceId: sensorDeviceId,
      );

  CanePairing withSensor(String? deviceId) => CanePairing(
    cameraSsid: cameraSsid,
    cameraPassphrase: cameraPassphrase,
    sensorDeviceId: deviceId,
  );

  static CanePairing? parseSetupCode(String code) {
    final uri = Uri.tryParse(code.trim());
    if (uri == null || uri.scheme != 'naedim' || uri.host != 'pair') {
      return null;
    }
    final Map<String, String> fields;
    try {
      fields = uri.queryParameters;
    } on FormatException {
      return null;
    }
    if (fields['v'] != '1') return null;
    final pairing = CanePairing(
      cameraSsid: fields['ssid'] ?? '',
      cameraPassphrase: fields['pass'] ?? '',
    );
    return pairing.hasCamera ? pairing : null;
  }

  String get setupCode => Uri(
    scheme: 'naedim',
    host: 'pair',
    queryParameters: {'v': '1', 'ssid': cameraSsid, 'pass': cameraPassphrase},
  ).toString();

  Map<String, Object?> toJson() => {
    'cameraSsid': cameraSsid,
    'cameraPassphrase': cameraPassphrase,
    'sensorDeviceId': sensorDeviceId,
  };

  factory CanePairing.fromJson(Map<String, Object?> json) {
    String text(String key) => switch (json[key]) {
      final String value => value,
      _ => '',
    };
    final sensor = text('sensorDeviceId');
    return CanePairing(
      cameraSsid: text('cameraSsid'),
      cameraPassphrase: text('cameraPassphrase'),
      sensorDeviceId: sensor.isEmpty ? null : sensor,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CanePairing &&
      other.cameraSsid == cameraSsid &&
      other.cameraPassphrase == cameraPassphrase &&
      other.sensorDeviceId == sensorDeviceId;

  @override
  int get hashCode => Object.hash(cameraSsid, cameraPassphrase, sensorDeviceId);
}
