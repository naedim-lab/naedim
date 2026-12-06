import '../model/settings.dart';

import '../protocol/haptic_command.dart';

abstract class SpeechOutput {
  void speak(String text, {bool interrupt = false});
  void stop();
  void setRate(double rate);
  void setLanguage(AppLanguage language);
}

abstract class PhoneHaptics {
  void play(HapticCommand command);
  void stop();
}

enum DispatchResult { sent, noContact, failed }

abstract class EmergencyDispatcher {
  /// Recheck [stillWanted] before opening the composer because dispatch may outlast cancellation.
  Future<DispatchResult> dispatch({
    required String name,
    required String phone,
    required String reason,
    AppLanguage language = AppLanguage.en,
    bool Function()? stillWanted,
  });

  Future<void> prepare();
}

class SilentSpeech implements SpeechOutput {
  @override
  void speak(String text, {bool interrupt = false}) {}
  @override
  void stop() {}
  @override
  void setRate(double rate) {}
  @override
  void setLanguage(AppLanguage language) {}
}

class NoPhoneHaptics implements PhoneHaptics {
  @override
  void play(HapticCommand command) {}
  @override
  void stop() {}
}

class NoDispatcher implements EmergencyDispatcher {
  @override
  Future<DispatchResult> dispatch({
    required String name,
    required String phone,
    required String reason,
    AppLanguage language = AppLanguage.en,
    bool Function()? stillWanted,
  }) async =>
      phone.trim().isEmpty ? DispatchResult.noContact : DispatchResult.sent;

  @override
  Future<void> prepare() async {}
}
