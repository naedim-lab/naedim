import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/app/controller.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/ui/screens/settings_screen.dart';

import '../support/harness.dart';
import '../support/shots.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('changing app and voice language persists after relaunch', (
    tester,
  ) async {
    final speech = RecordingSpeech();
    final c = makeController(services: Services(speech: speech));
    addTearDown(c.dispose);
    await pumpPhone(tester, c, tab: 2);
    await tester.tap(find.byType(DropdownButton<AppLanguage>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('한국어').last);
    await tester.pumpAndSettle();
    expect(c.settings.language, AppLanguage.ko);
    expect(find.text('켜짐'), findsNothing);
    expect(find.text('꺼짐'), findsNothing);
    expect(
      tester.getSize(find.byType(DropdownButton<AppLanguage>)).width,
      lessThan(180),
    );
    expect(find.text('앱 화면과 음성 안내에 사용해요.'), findsOneWidget);
    expect(find.text('설정'), findsOneWidget);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).locale,
      const Locale('ko'),
    );
    expect(speech.languages.last, AppLanguage.ko);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Naedim'), findsOneWidget);
    expect(find.text('SOS'), findsOneWidget);
    await tester.tap(find.byTooltip('설정'));
    await tester.pumpAndSettle();

    expect(find.text('알림'), findsOneWidget);
    await openSettingsPage(tester, '음성');
    await reveal(tester, SettingsPage, find.text('음성 미리 듣기'));
    await tester.tap(find.text('음성 미리 듣기'));
    await tester.pump();
    expect(speech.texts.last, '앞쪽에 사람.');
    await closeSettingsPage(tester);
    final restored = CaneSettings.fromJson(
      (c.store as MemorySettingsStore).value.toJson(),
    );
    await tester.pumpWidget(const SizedBox());
    final relaunched = makeController(settings: restored);
    addTearDown(relaunched.dispose);
    await pumpPhone(tester, relaunched, tab: 2);
    expect(find.text('언어'), findsWidgets);
    expect(find.text('한국어'), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<AppLanguage>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English').last);
    await tester.pumpAndSettle();
    expect(find.text('Used for the app and spoken alerts.'), findsOneWidget);
    expect(relaunched.settings.language, AppLanguage.en);
    expect(tester.takeException(), isNull);
  });

  for (var tab = 0; tab < 3; tab++) {
    testWidgets('Korean tab $tab reflows at 2x text', (tester) async {
      final c = makeController(
        settings: baseSettings.copyWith(language: AppLanguage.ko),
      );
      addTearDown(c.dispose);
      walk(c, const Duration(seconds: 2));
      c.engine.start();
      walkUntil(c, () => c.engine.primary != null);
      await pumpPhone(tester, c, tab: tab, textScale: 2);
      expect(tester.takeException(), isNull);
    });
  }
}
