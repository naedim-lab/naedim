import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/model/events.dart';
import 'package:naedim/core/model/hazard.dart';
import 'package:naedim/core/model/settings.dart';

import '../support/shots.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('guide: path clear', (tester) async {
    final c = makeController();
    walk(c, const Duration(seconds: 1));
    c.engine.start();
    walk(c, const Duration(seconds: 1));
    await pumpPhone(tester, c);
    await shoot(tester, '01_guide_clear');
    await pumpPhone(tester, c, brightness: Brightness.light);
    await shoot(tester, '01_guide_clear_light');
    await pumpPhone(tester, c, textScale: 2);
    await shoot(tester, '01_guide_clear_large');
  });

  testWidgets('guide: warning, obstacle ahead', (tester) async {
    final c = makeController();
    walk(c, const Duration(seconds: 1));
    c.engine.start();
    walkUntil(c, () => c.engine.primary?.severity == Severity.warning);
    walk(c, const Duration(milliseconds: 300));
    await pumpPhone(tester, c);
    await shoot(tester, '02_guide_warning');
  });

  testWidgets('guide: named hazard to the side', (tester) async {
    final c = makeController();
    walk(c, const Duration(seconds: 1));
    c.engine.start();
    walkUntil(
      c,
      () =>
          c.engine.primary?.kind == HazardKind.cyclist &&
          c.engine.primary?.zone == Zone.left,
    );
    await pumpPhone(tester, c);
    await shoot(tester, '03_guide_bicycle_left');
  });

  testWidgets('guide: stop at a drop-off', (tester) async {
    final c = makeController();
    walk(c, const Duration(seconds: 1));
    c.engine.start();
    walkUntil(
      c,
      () =>
          c.engine.primary?.severity == Severity.danger &&
          c.engine.primary?.kind == HazardKind.dropOff,
    );
    await pumpPhone(tester, c);
    await shoot(tester, '04_guide_stop');
    await pumpPhone(tester, c, brightness: Brightness.light);
    await shoot(tester, '05_guide_stop_light');
  });

  testWidgets('guide: one unit down, and both', (tester) async {
    final c = makeController();
    walk(c, const Duration(seconds: 1));
    c.engine.start();
    walk(c, const Duration(seconds: 2));
    c.sim!.cameraPowered = false;
    walkUntil(c, () => c.engine.primary != null);
    await pumpPhone(tester, c);
    await shoot(tester, '06_guide_sensor_only');
    c.sim!.sensorPowered = false;
    walk(c, const Duration(seconds: 3));
    await pumpPhone(tester, c);
    await shoot(tester, '07_guide_offline');
  });

  testWidgets('guide: paused, light', (tester) async {
    final c = makeController();
    walk(c, const Duration(seconds: 2));
    await pumpPhone(tester, c, brightness: Brightness.light);
    await shoot(tester, '08_guide_paused_light');
  });

  testWidgets('guide: large text', (tester) async {
    final c = makeController();
    walk(c, const Duration(seconds: 1));
    c.engine.start();
    walkUntil(c, () => c.engine.primary?.severity == Severity.warning);
    await pumpPhone(tester, c, textScale: 1.6);
    await shoot(tester, '09_guide_large_text');
  });

  testWidgets('activity', (tester) async {
    final c = makeController();
    walk(c, const Duration(seconds: 1));
    c.engine.start();
    walk(c, const Duration(seconds: 20));
    c.sim!.cameraPowered = false;
    walk(c, const Duration(seconds: 12));
    c.sim!.cameraPowered = true;
    walk(c, const Duration(seconds: 22));
    await pumpPhone(tester, c, tab: 1);
    await shoot(tester, '10_activity');
    await pumpPhone(tester, makeController(), tab: 1);
    await shoot(tester, '11_activity_empty');
  });

  testWidgets('cane', (tester) async {
    final c = makeController();
    walk(c, const Duration(seconds: 1));
    c.engine.start();
    walkUntil(c, () => c.engine.primary?.kind == HazardKind.person);
    await pumpPhone(tester, c, tab: 1);
    await shoot(tester, '12_cane');
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Tests and demo'),
      300,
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
    await shoot(tester, '12_cane_tools');
    await tester.drag(find.byType(ListView).last, const Offset(0, -640));
    await tester.pump(const Duration(milliseconds: 300));
    await shoot(tester, '13_cane_sensor_view');
    await tester.drag(find.byType(ListView).last, const Offset(0, -900));
    await tester.pump(const Duration(milliseconds: 300));
    await shoot(tester, '14_cane_demo_controls');
  });

  testWidgets('cane: light, low battery, unit lost', (tester) async {
    final c = makeController();
    c.sim!.cameraBatteryPercent = 12;
    walk(c, const Duration(seconds: 3));
    c.sim!.sensorPowered = false;
    walk(c, const Duration(seconds: 3));
    await pumpPhone(tester, c, tab: 1, brightness: Brightness.light);
    await shoot(tester, '15_cane_degraded_light');
  });

  testWidgets('settings', (tester) async {
    final c = makeController();
    await pumpPhone(tester, c, tab: 2);
    await shoot(tester, '16_settings');
    await openSettingsPage(tester, 'Alerts');
    await shoot(tester, '17_settings_alerts');
    await closeSettingsPage(tester);
    await openSettingsPage(tester, 'Voice');
    await shoot(tester, '17_settings_voice');
    await closeSettingsPage(tester);
    await openSettingsPage(tester, 'Emergency');
    await shoot(tester, '18_settings_emergency');
    await closeSettingsPage(tester);
    await pumpPhone(tester, c, tab: 2, brightness: Brightness.light);
    await shoot(tester, '19_settings_light');
    await openSettingsPage(tester, 'Named objects');
    await shoot(tester, '19_settings_named_light');
  });

  testWidgets('emergency', (tester) async {
    final c = makeController(
      settings: baseSettings.copyWith(emergencyCountdownS: 30),
    );
    walk(c, const Duration(seconds: 1));
    c.engine.start();
    walk(c, const Duration(seconds: 2));
    c.sim!.dropCane();
    walkUntil(c, () => c.engine.emergency is EmergencyCountdown);
    walk(c, const Duration(seconds: 7));
    await pumpPhone(tester, c);
    await shoot(tester, '20_emergency_countdown');
    walkUntil(c, () => c.engine.emergency is EmergencyActive);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    walk(c, const Duration(milliseconds: 200));
    await pumpPhone(tester, c);
    await shoot(tester, '21_emergency_active');
  });

  testWidgets('onboarding', (tester) async {
    final c = makeController(settings: const CaneSettings());
    await pumpPhone(tester, c);
    await shoot(tester, '22_onboarding_welcome');
    await tester.tap(find.text('Continue'));
    await tester.pump(const Duration(milliseconds: 300));
    await shoot(tester, '23_onboarding_pad');
    await tester.tap(find.text('Continue'));
    await tester.pump(const Duration(milliseconds: 300));
    await shoot(tester, '24_onboarding_connect');
    await tester.tap(find.text('Continue'));
    await tester.pump(const Duration(milliseconds: 300));
    await shoot(tester, '25_onboarding_contact');
  });
}
