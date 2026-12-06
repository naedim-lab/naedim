import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/guidance/phrases.dart';
import 'package:naedim/core/model/events.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/l10n/copy.dart';

import '../support/harness.dart';

void main() {
  test('language survives serialization and legacy settings load', () {
    final settings = CaneSettings.fromJson(
      jsonDecode(
        jsonEncode(
          const CaneSettings(
            language: AppLanguage.ko,
            speechRate: 0.65,
          ).toJson(),
        ),
      ) as Map<String, dynamic>,
    );
    expect(settings.language, AppLanguage.ko);
    expect(settings.copyWith(phoneVibration: false).language, AppLanguage.ko);
    for (final value in [null, 'fr', 123, {}, []]) {
      expect(
        CaneSettings.fromJson({'language': value}).language,
        AppLanguage.en,
      );
    }
    expect(CaneSettings.fromJson({}).language, AppLanguage.en);
  });

  test('JSON catalogs match and generated ARB is current', () {
    final catalogs = <String, Map<String, dynamic>>{};
    for (final language in ['en', 'ko']) {
      final source = jsonDecode(
        File('lib/l10n/$language.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final generated = jsonDecode(
        File('lib/l10n/arb/app_$language.arb').readAsStringSync(),
      );
      expect(
        generated,
        source,
        reason:
            'lib/l10n/{en,ko}.json are the only copy sources; arb/ and '
            'generated/ are outputs. Edit the JSON, then run '
            '`dart run tool/generate_l10n.dart` from apps/companion.',
      );
      catalogs[language] = source;
    }
    final keys = catalogs['en']!.keys
        .where((key) => !key.startsWith('@'))
        .toSet();
    expect(
      catalogs['ko']!.keys.where((key) => !key.startsWith('@')).toSet(),
      keys,
    );
    for (final key in keys) {
      expect(catalogs['ko']![key], isNotEmpty, reason: key);
      final placeholders = RegExp(r'\{\w+\}');
      expect(
        placeholders
            .allMatches(catalogs['ko']![key] as String)
            .map((m) => m[0])
            .toSet(),
        placeholders
            .allMatches(catalogs['en']![key] as String)
            .map((m) => m[0])
            .toSet(),
        reason: key,
      );
    }
  });

  test('Korean copy uses 해요체 except the automatic emergency SMS', () {
    const automaticSms = {
      'automaticMessage',
      'fallReason',
      'manualReason',
      'locationUnavailable',
    };
    final ko = jsonDecode(
      File('lib/l10n/ko.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final formal = RegExp('니다|십시오');
    for (final MapEntry(:key, :value) in ko.entries) {
      if (key.startsWith('@') || value is! String) continue;
      final sms = automaticSms.contains(key);
      expect(
        formal.hasMatch(value),
        sms,
        reason:
            '$key: SEED writing (seed-design.io/foundations/writing) uses '
            '~요 everywhere, safety warnings included (멈춰 주세요, '
            '충전해 주세요). Only messages sent automatically about a '
            'situation that needs care use ~니다, which here is the '
            'emergency SMS.',
      );
    }
  });

  test('Korean speech, history, and SOS use the chosen locale', () {
    final h = Harness(settings: const CaneSettings(language: AppLanguage.ko));
    addTearDown(h.engine.dispose);
    expect(h.speech.languages.last, AppLanguage.ko);
    expect(h.speech.texts.last, '안내를 시작해요.');
    h.runUntil(() => h.engine.primary != null);
    expect(h.speech.texts.last, contains('앞쪽에 장애물'));
    expect(h.speech.texts.last, isNot(contains('ahead')));
    final hazard = h.engine.events.firstWhere(
      (e) => e.type == EventType.hazard,
    );
    expect(hazard.titleFor(AppLanguage.en), 'Obstacle ahead');
    expect(hazard.titleFor(AppLanguage.ko), '앞쪽에 장애물');
    h.engine.triggerEmergency(EmergencyReason.manual);
    expect(h.speech.texts.last, contains('5초 뒤'));
    expect(h.speech.texts.last, contains('괜찮아요'));
    h.engine.cancelEmergency();
    expect(h.speech.texts.last, '취소했어요.');
    h.engine.updateSettings(
      h.engine.settings.copyWith(language: AppLanguage.en),
    );
    expect(h.speech.languages.last, AppLanguage.en);
    expect(hazard.titleFor(AppLanguage.ko), '앞쪽에 장애물');
    expect(h.engine.describeScene(), contains('Obstacle ahead'));
    expect(Phrases.distance(2.5, DistanceUnit.meters, AppLanguage.ko), '2.5미터');
    expect(
      Phrases.distance(0.3, DistanceUnit.meters, AppLanguage.ko),
      copyFor(AppLanguage.ko).veryClose,
    );
  });
}
