import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter_tts/flutter_tts.dart';

import '../core/services/outputs.dart';
import '../core/model/settings.dart';

class TtsSpeech implements SpeechOutput {
  TtsSpeech() {
    _ready = _init();
  }

  final _tts = FlutterTts();
  late Future<void> _ready;
  AppLanguage _language = AppLanguage.en;
  bool _speaking = false;
  String? _waiting;

  int _turn = 0;

  Future<void> _init() async {
    try {
      await _tts.awaitSpeakCompletion(false);
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        await _tts.setAudioAttributesForNavigation();
      } else if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [
          IosTextToSpeechAudioCategoryOptions.duckOthers,
          IosTextToSpeechAudioCategoryOptions.mixWithOthers,
        ], IosTextToSpeechAudioMode.voicePrompt);
      }
      await _tts.setLanguage(_language.speechLocale);
    } catch (_) {}
    _tts.setCompletionHandler(_onDone);
    _tts.setCancelHandler(() => _speaking = false);
    _tts.setErrorHandler((_) => _onDone());
  }

  void _onDone() {
    _speaking = false;
    final next = _waiting;
    _waiting = null;
    if (next != null) _start(next);
  }

  void _start(String text) {
    _speaking = true;
    final turn = _turn;
    unawaited(
      _ready
          .then((_) async {
            if (turn != _turn) return;
            await _tts.speak(text);
          })
          .catchError((Object _) {
            _speaking = false;
          }),
    );
  }

  @override
  void speak(String text, {bool interrupt = false}) {
    if (!_speaking) {
      _waiting = null;
      _start(text);
    } else if (interrupt) {
      // Stop first for consistent queue behavior across Android and iOS. Stop fires the cancel handler.
      _waiting = null;
      final turn = ++_turn;
      unawaited(
        _tts.stop().catchError((Object _) {}).whenComplete(() {
          if (turn == _turn) _start(text);
        }),
      );
    } else {
      _waiting = text;
    }
  }

  @override
  void stop() {
    _turn++;
    _waiting = null;
    _speaking = false;
    unawaited(_tts.stop().catchError((Object _) {}));
  }

  @override
  void setLanguage(AppLanguage language) {
    if (_language == language) return;
    _language = language;
    stop();
    _ready = _ready
        .then((_) => _tts.setLanguage(language.speechLocale))
        .then((_) {})
        .catchError((Object _) {});
  }

  @override
  void setRate(double rate) {
    _ready = _ready
        .then((_) => _tts.setSpeechRate(rate))
        .then((_) {})
        .catchError((Object _) {});
  }
}
