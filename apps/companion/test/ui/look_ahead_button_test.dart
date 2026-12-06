import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/app/controller.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/core/perception/detection.dart';
import 'package:naedim/core/protocol/imu_sample.dart';
import 'package:naedim/l10n/copy.dart';
import 'package:naedim/ui/screens/cane_tools_screen.dart';
import 'package:naedim/ui/screens/settings_screen.dart';
import 'package:naedim/ui/widgets/controls.dart';
import 'package:naedim/ui/widgets/look_ahead_button.dart';

import '../support/fakes.dart';
import '../support/shots.dart';

void main() {
  setUpAll(loadFonts);

  for (final language in AppLanguage.values) {
    testWidgets('Guide has three buttons with the cane, ${language.name}', (
      tester,
    ) async {
      final copy = copyFor(language);
      final c = makeController(
        settings: baseSettings.copyWith(language: language),
      );
      addTearDown(c.dispose);
      walk(c, const Duration(seconds: 2));
      await pumpPhone(tester, c);
      List<String> buttons() => [
        for (final b in tester.widgetList<StageButton>(
          find.byType(StageButton),
        ))
          b.label,
      ];
      expect(buttons(), [copy.startGuidance, copy.aroundMe, copy.sos]);
      c.engine.start();
      walk(c, const Duration(seconds: 2));
      await tester.pump();
      expect(buttons(), [copy.pauseGuidance, copy.aroundMe, copy.sos]);
    });

    for (final size in const [phone, Size(360, 800)]) {
      testWidgets(
        'Guide offers Look ahead on camera alone, ${language.name} $size',
        (tester) async {
          final handle = tester.ensureSemantics();
          final copy = copyFor(language);
          final c = makeController(
            settings: baseSettings.copyWith(language: language),
          );
          addTearDown(c.dispose);
          c.sim!.sensorPowered = false;
          c.engine.start();
          walk(c, const Duration(seconds: 3));
          await pumpPhone(tester, c);
          tester.view.physicalSize = size * 3;
          await tester.pump();
          final button = find.byType(LookAheadButton);
          expect(button.hitTestable(), findsOneWidget);
          expect(
            tester.getSemantics(button),
            matchesSemantics(
              label: copy.lookAheadAction,
              hint: copy.lookAheadManualNote,
              isButton: true,
              hasEnabledState: true,
              isEnabled: true,
              hasTapAction: true,
            ),
          );
          await tester.tap(button);
          await tester.pump();
          expect(c.engine.lookingAhead, isTrue);

          c.sim!.cameraPowered = false;
          walk(c, const Duration(seconds: 4));
          await tester.pump();
          expect(button, findsNothing);
          expect(tester.takeException(), isNull);
          handle.dispose();
        },
      );
    }
  }

  testWidgets('a late Bluetooth batch does not bring up Look ahead', (
    tester,
  ) async {
    final sensor = FakeSensorLink();
    final camera = FakeCameraLink();
    final c = makeController(
      settings: baseSettings.copyWith(demoMode: false),
      services: Services(sensorLink: (_) => sensor, cameraLink: (_) => camera),
    );
    sensor.imu.add(
      const ImuSample(
        seq: 1,
        pitchDeg: 0,
        rollDeg: 0,
        headingDeg: 0,
        accelG: (0, 0, 1),
        gyroDps: 0,
      ),
    );
    await pumpPhone(tester, c);
    var seq = 0;
    Future<void> withoutImu(Duration span) async {
      for (var t = Duration.zero; t < span; t += const Duration(seconds: 1)) {
        c.tick(const Duration(seconds: 1));
        camera.frame.add(CameraFrame(seq: ++seq, annotations: const []));
      }
      await tester.pump();
    }

    final button = find.byType(LookAheadButton);
    await withoutImu(const Duration(seconds: 1));
    expect(c.engine.cameraAlive, isTrue);
    expect(c.engine.cameraOrientationKnown, isFalse);
    expect(c.engine.imuAlive, isTrue);
    expect(button, findsNothing);

    await withoutImu(const Duration(seconds: 1));
    expect(c.engine.cameraAlive, isTrue);
    expect(c.engine.imuAlive, isFalse);
    expect(button, findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('Cane tools can look ahead with or without the cane', (
    tester,
  ) async {
    final camera = FakeCameraLink();
    final c = makeController(
      settings: baseSettings.copyWith(demoMode: false),
      services: Services(
        sensorLink: (_) => FakeSensorLink(),
        cameraLink: (_) => camera,
      ),
    );
    await pumpPhone(tester, c);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await reveal(tester, SettingsScreen, find.byIcon(Icons.science_outlined));
    await tester.tap(find.byIcon(Icons.science_outlined));
    await tester.pumpAndSettle();
    final button = find.descendant(
      of: find.byType(CaneToolsScreen),
      matching: find.byType(LookAheadButton),
    );
    await reveal(tester, CaneToolsScreen, button);

    await tester.tap(button);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(copyFor(AppLanguage.en).lookAheadUnavailable), findsOne);

    c.engine.start();
    camera.frame.add(const CameraFrame(seq: 1, annotations: []));
    await tester.pump();
    c.tick(const Duration(milliseconds: 50));
    await tester.pump();
    ScaffoldMessenger.of(tester.element(button)).clearSnackBars();
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pump();
    expect(c.engine.lookingAhead, isTrue);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });
}
