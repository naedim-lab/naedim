import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/platform/tts_speech.dart';

void main() {
  testWidgets(
    'TTS selects Korean before speaking and switches back to English',
    (tester) async {
      const channel = MethodChannel('flutter_tts');
      final calls = <MethodCall>[];
      final koreanReady = Completer<void>();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'setLanguage' && call.arguments == 'ko-KR') {
          await koreanReady.future;
        }
        return 1;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final speech = TtsSpeech();
      speech.setLanguage(AppLanguage.ko);
      speech.speak('앞쪽에 사람, 2미터.');
      await tester.pump();
      expect(calls.where((call) => call.method == 'speak'), isEmpty);
      koreanReady.complete();
      await tester.pump();
      final koreanIndex = calls.lastIndexWhere(
        (call) => call.method == 'setLanguage' && call.arguments == 'ko-KR',
      );
      final spokenIndex = calls.indexWhere((call) => call.method == 'speak');
      expect(koreanIndex, greaterThanOrEqualTo(0));
      expect(spokenIndex, greaterThan(koreanIndex));
      speech.setLanguage(AppLanguage.en);
      speech.speak('Person ahead, 2 meters.');
      await tester.pump();
      expect(
        calls.lastWhere((call) => call.method == 'setLanguage').arguments,
        'en-US',
      );
      expect(calls.last.method, 'speak');
      speech.stop();
      await tester.pump();
    },
  );
}
