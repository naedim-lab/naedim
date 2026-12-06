import 'package:naedim/core/model/settings.dart';
import 'package:naedim/core/protocol/haptic_command.dart';
import 'package:naedim/core/services/outputs.dart';

class RecordingSpeech implements SpeechOutput {
  final said = <(Duration, String)>[];
  Duration Function() clock = () => Duration.zero;

  List<String> get texts => [for (final (_, t) in said) t];

  @override
  void speak(String text, {bool interrupt = false}) =>
      said.add((clock(), text));
  @override
  void stop() {}
  @override
  void setRate(double rate) {}
  @override
  void setLanguage(AppLanguage language) {}
}

class RecordingPhoneHaptics implements PhoneHaptics {
  final played = <HapticCommand>[];
  int stops = 0;
  @override
  void play(HapticCommand command) => played.add(command);
  @override
  void stop() => stops++;
}
