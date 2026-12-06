import '../core/model/settings.dart';
import 'copy.dart';

String localizedDiagnostic(String message, AppLanguage language) {
  final en = copyFor(AppLanguage.en);
  final copy = copyFor(language);
  final messages = <String, String>{
    en.connectionProblem: copy.connectionProblem,
    en.pairingBoth: copy.pairingBoth,
    en.pairingName: copy.pairingName,
    en.pairingNameLong: copy.pairingNameLong,
    en.pairingPasswordCharacters: copy.pairingPasswordCharacters,
    en.pairingPasswordLength: copy.pairingPasswordLength,
    en.bluetoothPermission: copy.bluetoothPermission,
    en.bluetoothOff: copy.bluetoothOff,
    en.bluetoothUnsupported: copy.bluetoothUnsupported,
    en.bluetoothNotReady: copy.bluetoothNotReady,
    en.bluetoothRetry: copy.bluetoothRetry,
    en.sensorNotFound: copy.sensorNotFound,
    en.boundSensorNotFound: copy.boundSensorNotFound,
    en.linkDisconnected: copy.linkDisconnected,
    en.sensorVersionMissing: copy.sensorVersionMissing,
    en.sensorVersionMismatch: copy.sensorVersionMismatch,
    en.cameraVersionMissing: copy.cameraVersionMissing,
    en.cameraNotAnswering: copy.cameraNotAnswering,
    en.cameraNotReachable: copy.cameraNotReachable,
    en.cameraRetry: copy.cameraRetry,
    en.cameraVersionMismatch: copy.cameraVersionMismatch,
    en.cameraNotSetup: copy.cameraNotSetup,
    en.cameraWifiNotFound: copy.cameraWifiNotFound,
    en.cameraWifiFailed: copy.cameraWifiFailed,
  };
  return messages[message] ??
      (language == AppLanguage.en ? message : copy.connectionProblem);
}
