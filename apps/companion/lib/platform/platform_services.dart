import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/controller.dart';
import '../core/links/ble_sensor_link.dart';
import '../core/links/ws_camera_link.dart';
import '../core/model/pairing.dart';
import '../core/model/settings.dart';
import '../l10n/copy.dart';
import 'ble_transport.dart';
import 'emergency_dispatch.dart';
import 'phone_vibration.dart';
import 'phone_camera_link.dart';
import 'telemetry_recorder.dart';
import 'tflite_detector.dart';
import 'tts_speech.dart';

export 'prefs_settings_store.dart';

class PrefsPairingStore implements PairingStore {
  static const _key = 'pairing.v1';

  @override
  Future<CanePairing> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return const CanePairing();
      return CanePairing.fromJson(jsonDecode(raw) as Map<String, Object?>);
    } catch (_) {
      return const CanePairing();
    }
  }

  @override
  Future<void> save(CanePairing pairing) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(pairing.toJson()));
  }
}

const _wifi = MethodChannel('dev.naedim/wifi');

/// Android binds app sockets to the cane's Wi-Fi access point. On iOS the user joins in Settings.
Future<String?> _joinCameraWifi(CanePairing pairing) async {
  if (!Platform.isAndroid) return null;
  if (!pairing.hasCamera) {
    return copyFor(AppLanguage.en).cameraNotSetup;
  }
  try {
    final ok = await _wifi.invokeMethod<bool>('join', {
      'ssid': pairing.cameraSsid.trim(),
      'passphrase': pairing.cameraPassphrase,
    });
    return ok == true ? null : copyFor(AppLanguage.en).cameraWifiNotFound;
  } on PlatformException catch (e) {
    return e.message ?? copyFor(AppLanguage.en).cameraWifiFailed;
  } on MissingPluginException {
    return null;
  }
}

AppLanguage _serviceLanguage = AppLanguage.en;
void _setLanguage(AppLanguage language) {
  _serviceLanguage = language;
  if (!Platform.isAndroid || !_serviceWanted) return;
  _serviceWork = _serviceWork
      .then((_) async {
        if (!await FlutterForegroundTask.isRunningService) return;
        final copy = copyFor(_serviceLanguage);
        await FlutterForegroundTask.updateService(
          notificationTitle: copy.serviceTitle,
          notificationText: copy.serviceText,
        );
      })
      .catchError((Object _) {});
}

bool _serviceWanted = false;
Future<void> _serviceWork = Future.value();

void _keepAlive(bool running) {
  if (!Platform.isAndroid) return;
  _serviceWanted = running;
  _serviceWork = _serviceWork.then((_) => _applyService());
}

Future<void> _applyService() async {
  try {
    final wanted = _serviceWanted;
    final isRunning = await FlutterForegroundTask.isRunningService;
    if (wanted == isRunning) return;
    if (!wanted) {
      await FlutterForegroundTask.stopService();
      return;
    }
    final permission =
        await FlutterForegroundTask.checkNotificationPermission();
    if (permission != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }
    if (!_serviceWanted) return;
    await FlutterForegroundTask.startService(
      serviceTypes: [ForegroundServiceTypes.connectedDevice],
      notificationTitle: copyFor(_serviceLanguage).serviceTitle,
      notificationText: copyFor(_serviceLanguage).serviceText,
    );
  } catch (e) {
    debugPrint('Foreground service: $e');
  }
}

Future<Services> buildPlatformServices({
  AppLanguage language = AppLanguage.en,
}) async {
  _serviceLanguage = language;
  if (Platform.isAndroid) {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'guidance',
        channelName: copyFor(language).serviceChannel,
        channelDescription: copyFor(language).serviceChannelDescription,
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
  }
  return Services(
    speech: TtsSpeech(),
    onLanguageChanged: _setLanguage,
    phoneHaptics: PhoneVibration(),
    dispatcher: SmsDispatcher(),
    modelDetector: (model) => TfliteDetector(model: model),
    phoneCameraLink: PhoneCameraLink.new,
    sensorLink: (access) => BleSensorLink(
      UniversalBleTransport(),
      boundDevice: () => access.pairing.sensorDeviceId,
      onBound: access.bindSensor,
    ),
    cameraLink: (access) =>
        WsCameraLink(joinWifi: () => _joinCameraWifi(access.pairing)),
    pairingStore: PrefsPairingStore(),
    onGuidanceChanged: kIsWeb ? null : _keepAlive,
    probe: TelemetryRecorder.onDevice(),
  );
}
