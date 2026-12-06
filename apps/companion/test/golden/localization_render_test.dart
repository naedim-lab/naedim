import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/model/events.dart';
import 'package:naedim/core/model/hazard.dart';
import 'package:naedim/core/model/settings.dart';

import '../support/shots.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('Korean settings and compact language dropdown', (tester) async {
    final c = makeController(
      settings: baseSettings.copyWith(language: AppLanguage.ko),
    );
    addTearDown(c.dispose);
    walk(c, const Duration(seconds: 2));
    await pumpPhone(tester, c, tab: 2);
    await shoot(tester, 'ko_01_settings');
    await tester.tap(find.byType(DropdownButton<AppLanguage>));
    await tester.pumpAndSettle();
    await shoot(tester, 'ko_06_language_options');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Korean live guidance', (tester) async {
    final c = makeController(
      settings: baseSettings.copyWith(language: AppLanguage.ko),
    );
    addTearDown(c.dispose);
    walk(c, const Duration(seconds: 2));
    c.engine.start();
    walkUntil(c, () => c.engine.primary?.severity == Severity.warning);
    await pumpPhone(tester, c);
    await shoot(tester, 'ko_02_guidance');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Korean overview and activity', (tester) async {
    final c = makeController(
      settings: baseSettings.copyWith(language: AppLanguage.ko),
    );
    addTearDown(c.dispose);
    walk(c, const Duration(seconds: 2));
    c.engine.start();
    walkUntil(c, () => c.engine.primary?.severity == Severity.warning);
    await pumpPhone(tester, c, tab: 1);
    await shoot(tester, 'ko_03_overview');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Korean emergency', (tester) async {
    final c = makeController(
      settings: baseSettings.copyWith(language: AppLanguage.ko),
    );
    addTearDown(c.dispose);
    walk(c, const Duration(seconds: 2));
    c.engine.triggerEmergency(EmergencyReason.possibleFall);
    await pumpPhone(tester, c);
    await shoot(tester, 'ko_04_emergency');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Korean light theme', (tester) async {
    final c = makeController(
      settings: baseSettings.copyWith(language: AppLanguage.ko),
    );
    addTearDown(c.dispose);
    walk(c, const Duration(seconds: 2));
    c.engine.start();
    await pumpPhone(tester, c, brightness: Brightness.light);
    await shoot(tester, 'ko_05_guide_light');
    expect(tester.takeException(), isNull);
  });
}
