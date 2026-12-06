import 'dart:ui' show CheckedState;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/app/controller.dart';
import 'package:naedim/core/model/events.dart';
import 'package:naedim/core/model/hazard.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/ui/screens/settings_screen.dart';

import '../support/fakes.dart';
import '../support/shots.dart';

List<String> spokenLabels(WidgetTester tester) {
  final out = <String>[];
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    if (!data.flagsCollection.isHidden && data.label.isNotEmpty) {
      out.add(data.label);
    }
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return out;
}

void main() {
  setUpAll(loadFonts);

  for (final brightness in Brightness.values) {
    for (final (tab, name) in [
      (0, 'Guide'),
      (1, 'Overview'),
      (2, 'Settings'),
    ]) {
      testWidgets('$name meets the guidelines, ${brightness.name}', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        final c = makeController();
        walk(c, const Duration(seconds: 1));
        c.engine.start();
        walkUntil(c, () => c.engine.primary?.severity == Severity.warning);
        await pumpPhone(tester, c, tab: tab, brightness: brightness);

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });
    }
  }

  for (final brightness in Brightness.values) {
    testWidgets(
      'every Settings page meets the guidelines, ${brightness.name}',
      (tester) async {
        final handle = tester.ensureSemantics();
        final c = makeController(
          services: Services(
            sensorLink: (_) => FakeSensorLink(),
            cameraLink: (_) => FakeCameraLink(),
          ),
        );
        await pumpPhone(tester, c, tab: 2, brightness: brightness);
        for (final page in [
          'Alerts',
          'Voice',
          'Named objects',
          'Emergency',
          'Cane setup',
        ]) {
          await openSettingsPage(tester, page);
          expect(find.byType(SettingsPage), findsOneWidget, reason: page);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          await closeSettingsPage(tester);
        }
        await tester.pumpWidget(const SizedBox());
        c.dispose();
        handle.dispose();
      },
    );
  }

  for (final scale in [1.3, 2.0]) {
    testWidgets('every Settings page survives text at ${scale}x', (
      tester,
    ) async {
      final c = makeController(
        services: Services(
          sensorLink: (_) => FakeSensorLink(),
          cameraLink: (_) => FakeCameraLink(),
        ),
      );
      await pumpPhone(tester, c, tab: 2, textScale: scale);
      for (final page in [
        'Alerts',
        'Voice',
        'Named objects',
        'Emergency',
        'Cane setup',
      ]) {
        await openSettingsPage(tester, page);
        for (var i = 0; i < 8; i++) {
          await tester.drag(find.byType(ListView).last, const Offset(0, -500));
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(tester.takeException(), isNull, reason: page);
        await closeSettingsPage(tester);
      }
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    });
  }

  testWidgets('emergency and onboarding meet the guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    final c = makeController();
    walk(c, const Duration(seconds: 1));
    c.engine.triggerEmergency(EmergencyReason.manual);
    await pumpPhone(tester, c);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));

    await pumpPhone(tester, makeController(settings: const CaneSettings()));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  testWidgets('the Guide screen reads sensibly to a screen reader', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final c = makeController();
    walk(c, const Duration(seconds: 1));
    c.engine.start();
    walkUntil(c, () => c.engine.primary?.severity == Severity.warning);
    await pumpPhone(tester, c);

    final labels = spokenLabels(tester);
    final alert = labels.indexWhere(
      (l) => l.startsWith('Warning. Obstacle ahead'),
    );
    final pause = labels.indexOf('Pause guidance');
    final sos = labels.indexOf('SOS');
    expect(alert, isNonNegative, reason: '$labels');
    expect(labels, contains('Settings'));
    expect(
      labels.where(
        (label) =>
            label.startsWith('Cane connected. Cane battery') &&
            label.endsWith('Opens overview.'),
      ),
      hasLength(1),
    );
    expect(
      labels.where(
        (l) => l.startsWith('Field view. Left clear. Ahead: obstacle'),
      ),
      hasLength(1),
    );
    expect(alert, lessThan(pause));
    expect(pause, lessThan(sos));
    expect(labels.where((l) => l == 'Left' || l == 'Right'), isEmpty);
    handle.dispose();
  });

  testWidgets('the alert becomes a live region only when the voice is off', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    for (final speech in [true, false]) {
      final c = makeController(
        settings: baseSettings.copyWith(speechEnabled: speech),
      );
      walk(c, const Duration(seconds: 1));
      c.engine.start();
      walk(c, const Duration(milliseconds: 100));
      await pumpPhone(tester, c);
      final node = tester.getSemantics(
        find.bySemanticsLabel(RegExp('^Path clear')),
      );
      expect(
        node.getSemanticsData().flagsCollection.isLiveRegion,
        !speech,
        reason: 'speech $speech',
      );
    }
    handle.dispose();
  });

  testWidgets('switches and choices expose their state', (tester) async {
    final handle = tester.ensureSemantics();
    final c = makeController();
    await pumpPhone(tester, c, tab: 2);
    await openSettingsPage(tester, 'Alerts');

    final medium = tester
        .getSemantics(find.bySemanticsLabel('Medium'))
        .getSemanticsData();
    expect(medium.flagsCollection.isChecked, CheckedState.isTrue);
    expect(medium.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
    final gentle = tester
        .getSemantics(find.bySemanticsLabel('Gentle'))
        .getSemanticsData();
    expect(gentle.flagsCollection.isChecked, CheckedState.isFalse);

    expect(find.bySemanticsLabel('Decrease Alert range'), findsOneWidget);
    expect(find.bySemanticsLabel('Increase Alert range'), findsOneWidget);
    final range = tester
        .getSemantics(find.bySemanticsLabel('Alert range'))
        .getSemanticsData();
    expect(range.value, '2.5 m');
    handle.dispose();
  });

  for (final scale in [1.3, 2.0]) {
    for (final (tab, name) in [
      (0, 'Guide'),
      (1, 'Overview'),
      (2, 'Settings'),
    ]) {
      testWidgets('$name survives text at ${scale}x', (tester) async {
        final c = makeController();
        walk(c, const Duration(seconds: 1));
        c.engine.start();
        walkUntil(c, () => c.engine.primary?.severity == Severity.danger);
        await pumpPhone(tester, c, tab: tab, textScale: scale);
        if (tab == 0) {
          expect(find.text('Pause guidance').hitTestable(), findsOneWidget);
          expect(find.text('Around me').hitTestable(), findsOneWidget);
          expect(find.text('SOS').hitTestable(), findsOneWidget);
        }
        if (tab == 2) {
          for (var i = 0; i < 12; i++) {
            await tester.drag(
              find.byType(ListView).last,
              const Offset(0, -500),
            );
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('cane tools remain usable at ${scale}x', (tester) async {
      final c = makeController();
      walk(c, const Duration(seconds: 2));
      await pumpPhone(tester, c, tab: 2, textScale: scale);
      await tester.scrollUntilVisible(
        find.text('Tests and demo'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView).last,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await Scrollable.ensureVisible(
        tester.element(find.text('Tests and demo')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tests and demo'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Test the pad'),
        150,
        scrollable: find
            .descendant(
              of: find.byType(ListView).last,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Test the pad'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Street'),
        150,
        scrollable: find
            .descendant(
              of: find.byType(ListView).last,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Street'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('emergency and onboarding survive text at 2x', (tester) async {
    final c = makeController();
    walk(c, const Duration(seconds: 1));
    c.engine.triggerEmergency(EmergencyReason.possibleFall);
    await pumpPhone(tester, c, textScale: 2);
    expect(tester.takeException(), isNull);

    await pumpPhone(
      tester,
      makeController(settings: const CaneSettings()),
      textScale: 2,
    );
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Continue'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('narrow screens keep alerts visible and settings readable', (
    tester,
  ) async {
    final c = makeController();
    walk(c, const Duration(seconds: 1));
    c.engine.start();
    walkUntil(
      c,
      () =>
          c.engine.primary?.severity == Severity.danger &&
          c.engine.primary?.kind == HazardKind.dropOff,
    );
    void expectFullyVisible(String label, {Rect? within}) {
      final finder = find.text(label);
      expect(finder, findsOneWidget, reason: label);
      final para = tester.renderObject<RenderParagraph>(
        find.descendant(of: finder, matching: find.byType(RichText)),
      );
      expect(para.didExceedMaxLines, isFalse, reason: '$label ellipsized');
      final rect = tester.getRect(finder);
      expect(
        rect.height,
        closeTo(tester.getSize(finder).height, 0.5),
        reason: '$label shrunk',
      );
      final bounds = within ?? const Rect.fromLTWH(0, 0, 320, 568);
      expect(rect.left, greaterThanOrEqualTo(bounds.left), reason: label);
      expect(rect.right, lessThanOrEqualTo(bounds.right), reason: label);
      expect(rect.top, greaterThanOrEqualTo(bounds.top), reason: label);
      expect(rect.bottom, lessThanOrEqualTo(bounds.bottom), reason: label);
    }

    for (final scale in [1.0, 2.0]) {
      await pumpPhone(tester, c, textScale: scale);
      tester.view.physicalSize = const Size(320, 568) * 2;
      tester.view.devicePixelRatio = 2;
      await tester.pump();
      expect(tester.takeException(), isNull, reason: '${scale}x');
      final viewport = tester.getRect(
        find
            .descendant(
              of: find.byType(SingleChildScrollView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expectFullyVisible('Drop-off ahead', within: viewport);
      expectFullyVisible('Stop', within: viewport);
      expect(
        find.byTooltip('Settings').hitTestable(),
        findsOneWidget,
        reason: '${scale}x',
      );
      expect(
        find.text('Connected').hitTestable(),
        findsOneWidget,
        reason: '${scale}x',
      );
      await tester.pumpWidget(const SizedBox());
    }

    final ko = makeController(
      settings: baseSettings.copyWith(language: AppLanguage.ko),
    );
    addTearDown(ko.dispose);
    walk(ko, const Duration(seconds: 1));
    ko.engine.start();
    walkUntil(ko, () => ko.engine.primary?.severity == Severity.warning);
    await pumpPhone(tester, ko, textScale: 2);
    tester.view.physicalSize = const Size(320, 568) * 2;
    tester.view.devicePixelRatio = 2;
    await tester.pump();
    expect(tester.takeException(), isNull);
    final koViewport = tester.getRect(
      find
          .descendant(
            of: find.byType(SingleChildScrollView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expectFullyVisible('경고', within: koViewport);
    expect(find.byTooltip('설정').hitTestable(), findsOneWidget);
    expect(find.text('연결됨').hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    await pumpPhone(tester, ko, tab: 1, textScale: 2);
    tester.view.physicalSize = const Size(320, 568) * 2;
    tester.view.devicePixelRatio = 2;
    await tester.pump();
    expect(tester.takeException(), isNull);
    expectFullyVisible('기기와 기록');
    await tester.pumpWidget(const SizedBox());

    final camOnly = makeController();
    addTearDown(camOnly.dispose);
    camOnly.sim!.sensorPowered = false;
    camOnly.engine.start();
    walk(camOnly, const Duration(seconds: 3));
    await pumpPhone(tester, camOnly, textScale: 2);
    tester.view.physicalSize = const Size(320, 568) * 2;
    tester.view.devicePixelRatio = 2;
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Look ahead').hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    await tester.pumpWidget(const SizedBox());
    await pumpPhone(tester, c, tab: 2, textScale: 2);
    tester.view.physicalSize = const Size(320, 568) * 2;
    tester.view.devicePixelRatio = 2;
    await tester.pump();
    await openSettingsPage(tester, 'Named objects');
    expect(find.text('Named objects'), findsOneWidget);
    final heading = tester.getRect(find.text('Named objects'));
    expect(heading.left, greaterThanOrEqualTo(0));
    expect(heading.top, greaterThanOrEqualTo(0));
    expect(heading.right, lessThanOrEqualTo(320));
    expect(heading.bottom, lessThanOrEqualTo(568));
    expect(tester.takeException(), isNull);
  });
}
