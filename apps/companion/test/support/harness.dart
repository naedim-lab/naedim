import 'dart:async';

import 'package:naedim/core/guidance/engine.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/core/protocol/haptic_command.dart';
import 'package:naedim/core/services/outputs.dart';
import 'package:naedim/core/sim/sim_cane.dart';
import 'package:naedim/core/sim/sim_world.dart';

class RecordingSpeech implements SpeechOutput {
  final said = <(Duration, String)>[];
  Duration Function() clock = () => Duration.zero;

  List<String> get texts => [for (final (_, t) in said) t];

  final interrupts = <Duration>[];

  @override
  void speak(String text, {bool interrupt = false}) {
    said.add((clock(), text));
    if (interrupt) interrupts.add(clock());
  }

  @override
  void stop() {}
  @override
  void setRate(double rate) {}
  final languages = <AppLanguage>[];
  @override
  void setLanguage(AppLanguage language) => languages.add(language);
}

class RecordingPhoneHaptics implements PhoneHaptics {
  final played = <HapticCommand>[];
  int stops = 0;
  @override
  void play(HapticCommand command) => played.add(command);
  @override
  void stop() => stops++;
}

class RecordingDispatcher implements EmergencyDispatcher {
  int prepared = 0;
  bool Function()? stillWanted;
  @override
  Future<void> prepare() async => prepared++;

  final calls = <(String, String, String)>[];
  DispatchResult result = DispatchResult.sent;

  Completer<DispatchResult>? pending;
  @override
  Future<DispatchResult> dispatch({
    required String name,
    required String phone,
    required String reason,
    AppLanguage language = AppLanguage.en,
    bool Function()? stillWanted,
  }) async {
    this.stillWanted = stillWanted;
    calls.add((name, phone, reason));
    final gate = pending;
    if (gate != null) return gate.future;
    return phone.isEmpty ? DispatchResult.noContact : result;
  }
}

class Harness {
  Harness({
    SimScenario? scenario,
    CaneSettings settings = const CaneSettings(),
    bool start = true,
  }) : sim = SimCane(scenario: scenario, connectDelay: Duration.zero) {
    speech.clock = () => now;
    engine = GuidanceEngine(
      sensor: sim.sensor,
      camera: sim.camera,
      settings: settings,
      speech: speech,
      phoneHaptics: phone,
      dispatcher: dispatcher,
      clock: () => now,
      wallClock: () => DateTime(2026, 10, 14, 9).add(now),
    );
    sim.sensor.connect();
    sim.camera.connect();
    run(const Duration(milliseconds: 500));
    if (start) engine.start();
  }

  final SimCane sim;
  final speech = RecordingSpeech();
  final phone = RecordingPhoneHaptics();
  final dispatcher = RecordingDispatcher();
  late final GuidanceEngine engine;
  Duration now = Duration.zero;

  void run(Duration span, {void Function()? each}) {
    final end = now + span;
    while (now < end) {
      now += const Duration(milliseconds: 50);
      sim.advance(now);
      engine.step();
      each?.call();
    }
  }

  void runUntil(
    bool Function() test, {
    Duration limit = const Duration(seconds: 60),
  }) {
    final end = now + limit;
    while (!test()) {
      if (now >= end) throw StateError('condition not reached within $limit');
      run(const Duration(milliseconds: 50));
    }
  }
}
