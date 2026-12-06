import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/app/controller.dart';
import 'package:naedim/core/guidance/engine.dart';
import 'package:naedim/core/model/events.dart';
import 'package:naedim/core/model/hazard.dart';
import 'package:naedim/core/model/pairing.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/core/protocol/haptic_command.dart';

import 'package:naedim/ui/screens/cane_tools_screen.dart';
import 'package:naedim/ui/screens/settings_screen.dart';
import 'package:naedim/ui/widgets/controls.dart';

import '../support/fakes.dart';
import '../support/harness.dart';
import '../support/shots.dart';

void main() {
  setUpAll(loadFonts);

  Future<void> openTestBed(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await reveal(tester, SettingsScreen, find.text('Tests and demo'));
    await tester.tap(find.text('Tests and demo'));
    await tester.pumpAndSettle();
  }

  testWidgets('test options show camera source alongside models', (
    tester,
  ) async {
    var espConnections = 0;
    final c = makeController(
      services: Services(
        sensorLink: (_) => FakeSensorLink(),
        cameraLink: (_) {
          espConnections++;
          return FakeCameraLink();
        },
        phoneCameraLink: (_) => FakeCameraLink(),
        modelDetector: (_) => ScriptedDetector(),
      ),
    );
    await pumpPhone(tester, c);
    await openTestBed(tester);
    await tester.tap(find.text('Phone camera'));
    await tester.pump();
    expect(c.usingPhoneCamera, isTrue);
    expect(c.sim, isNull);
    expect(espConnections, 0);
    await tester.tap(find.text('ESP32-CAM'));
    await tester.pump();
    expect(c.usingPhoneCamera, isFalse);
    expect(espConnections, 1);
    expect(find.text('Tests and demo'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('demo benchmark runs the selected model and reports failures', (
    tester,
  ) async {
    final detector = ScriptedDetector();
    final selected = <VisionModel>[];
    final c = makeController(
      services: Services(
        modelDetector: (model) {
          selected.add(model);
          return detector;
        },
      ),
    );
    await pumpPhone(tester, c);
    await openTestBed(tester);
    await tester.tap(find.text('Indoor D0'));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Benchmark selected model'),
      150,
      scrollable: find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await Scrollable.ensureVisible(
      tester.element(find.text('Benchmark selected model')),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Benchmark selected model'));
    await tester.pumpAndSettle();
    expect(selected, [VisionModel.indoor]);
    expect(find.textContaining('"result": "completed"'), findsOneWidget);
    detector.next = () async => throw StateError('test inference failure');
    await Scrollable.ensureVisible(
      tester.element(find.text('Benchmark selected model')),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Benchmark selected model'));
    await tester.pumpAndSettle();
    expect(find.textContaining('"result": "failed"'), findsOneWidget);
    expect(find.textContaining('test inference failure'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets(
    'Settings opens the test bed and model switching pauses guidance',
    (tester) async {
      final c = makeController();
      await pumpPhone(tester, c);
      c.engine.start();
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await reveal(tester, SettingsScreen, find.text('Tests and demo'));
      await tester.tap(find.text('Tests and demo'));
      await tester.pumpAndSettle();
      expect(find.text('Sidewalk D0'), findsOneWidget);
      await tester.ensureVisible(find.text('Indoor D0'));
      await tester.tap(find.text('Indoor D0'));
      await tester.pump();
      expect(c.settings.visionModel, VisionModel.indoor);
      expect(c.engine.running, isFalse);
      expect(
        (c.store as MemorySettingsStore).value.visionModel,
        VisionModel.indoor,
      );
      await tester.ensureVisible(find.text('Start guidance'));
      await tester.tap(find.text('Start guidance'));
      await tester.pump();
      expect(c.engine.running, isTrue);
      expect(find.text('Pause guidance'), findsOneWidget);
      walk(c, const Duration(seconds: 1));
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    },
  );

  testWidgets('first run: onboarding saves the contact and opens the app', (
    tester,
  ) async {
    final store = MemorySettingsStore();
    final c = AppController(
      store: store,
      services: Services(),
      settings: const CaneSettings(),
      autoTick: false,
    );
    await pumpPhone(tester, c);
    expect(find.text('A cane that sees further'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pump(const Duration(milliseconds: 300));
    walk(c, const Duration(seconds: 2));
    await tester.tap(find.text('Middle'));
    await tester.pump();
    expect(c.sim!.pad!.pattern, HapticPattern.tick);
    expect(c.sim!.pad!.center, 255);

    await tester.tap(find.text('Continue'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Continue'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField).first, 'Mina');
    await tester.enterText(find.byType(TextField).last, '+82 10 5550 0142');
    await tester.tap(find.text('Finish'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Start guidance'), findsOneWidget);
    expect(store.value.onboarded, isTrue);
    expect(store.value.emergencyContactName, 'Mina');
    expect(store.value.emergencyContactPhone, '+82 10 5550 0142');
  });

  testWidgets('start, see an alert, pause', (tester) async {
    final speech = RecordingSpeech();
    final c = makeController(services: Services(speech: speech));
    walk(c, const Duration(seconds: 2));
    await pumpPhone(tester, c);
    expect(find.text('Guidance is paused'), findsOneWidget);

    await tester.tap(find.text('Start guidance'));
    await tester.pump();
    expect(speech.texts.last, 'Guidance on.');
    expect(find.text('Path clear'), findsNothing);
    walk(c, const Duration(milliseconds: 100));
    await tester.pump();
    expect(find.text('Path clear'), findsOneWidget);

    walkUntil(c, () => c.engine.primary != null);
    await tester.pump();
    expect(find.text('Obstacle ahead'), findsOneWidget);
    expect(find.text('Warning'), findsOneWidget);

    await tester.tap(find.text('Around me'));
    await tester.pump();
    expect(speech.texts.last, startsWith('Obstacle ahead'));

    await tester.tap(find.text('Pause guidance'));
    await tester.pump();
    expect(find.text('Guidance is paused'), findsOneWidget);
    expect(c.engine.running, isFalse);
  });

  testWidgets('guide status uses the lower live battery and opens overview', (
    tester,
  ) async {
    final c = makeController();
    c.sim!.sensorBatteryPercent = 88;
    c.sim!.cameraBatteryPercent = 12;
    walk(c, const Duration(seconds: 2));
    final handle = tester.ensureSemantics();
    await pumpPhone(tester, c);
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Cane connected\. Cane battery 12%.*Low battery.*Opens overview',
        ),
      ),
      findsOneWidget,
    );

    c.sim!.cameraPowered = false;
    walk(c, const Duration(seconds: 3));
    await tester.pump();
    final status = find.bySemanticsLabel(
      RegExp(r'^Sensor unit only\. Cane battery 88%.*Opens overview'),
    );
    expect(status, findsOneWidget);
    await tester.tap(status);
    await tester.pumpAndSettle();
    expect(find.text('Cane battery'), findsOneWidget);
    expect(find.text('Activity'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('SOS shows the countdown and "I\'m okay" dismisses it', (
    tester,
  ) async {
    final c = makeController();
    walk(c, const Duration(seconds: 1));
    await pumpPhone(tester, c);
    await tester.tap(find.text('SOS'));
    await tester.pump();
    expect(find.text('Calling for help'), findsOneWidget);
    expect(find.text('Contacting Mina in'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('Settings'), findsNothing);

    walk(c, const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('3'), findsOneWidget);

    await tester.tap(find.text("I'm okay"));
    await tester.pump();
    expect(c.engine.emergency, isA<NoEmergency>());
    expect(find.text('Start guidance'), findsOneWidget);
  });

  testWidgets('settings change behaviour straight away and are saved', (
    tester,
  ) async {
    final store = MemorySettingsStore(baseSettings);
    final c = AppController(
      store: store,
      services: Services(),
      settings: baseSettings,
      autoTick: false,
    );
    await pumpPhone(tester, c, tab: 2);
    expect(find.text('2.5 m · Medium'), findsOneWidget);

    await openSettingsPage(tester, 'Alerts');
    expect(find.byType(SettingsPage), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Increase Alert range'));
    await tester.pump();
    expect(find.text('3.0 m'), findsOneWidget);
    expect(c.engine.settings.alertRangeM, 3.0);
    expect(store.value.alertRangeM, 3.0);

    await tester.tap(find.text('Feet'));
    await tester.pump();
    expect(store.value.unit, DistanceUnit.feet);

    final cameraLess = find.bySemanticsLabel('Decrease Pad range, camera');
    await reveal(tester, SettingsPage, cameraLess);
    await tester.tap(cameraLess);
    await tester.pump();
    expect(c.engine.settings.cameraRingM, 0.75);
    expect(store.value.cameraRingM, 0.75);

    final tofMore = find.bySemanticsLabel(
      'Increase Pad range, distance sensor',
    );
    await reveal(tester, SettingsPage, tofMore);
    await tester.tap(tofMore);
    await tester.pump();
    expect(c.engine.settings.tofRingM, 0.6);
    expect(store.value.tofRingM, 0.6);

    await reveal(tester, SettingsPage, find.text('Strong'));
    await tester.tap(find.text('Strong'));
    await tester.pump();
    expect(c.engine.settings.hapticStrength, HapticStrength.high);
    await closeSettingsPage(tester);
    expect(find.text('10 ft · Strong'), findsOneWidget);

    await openSettingsPage(tester, 'Named objects');
    await reveal(tester, SettingsPage, find.text('People'));
    await tester.tap(find.text('People'));
    await tester.pump();
    expect(store.value.mutedKinds, {HazardKind.person});
    await closeSettingsPage(tester);
    expect(find.text('5 of 6'), findsOneWidget);

    await openSettingsPage(tester, 'Emergency');
    await tester.tap(
      find.bySemanticsLabel('Increase Countdown before calling'),
    );
    await tester.pump();
    expect(
      store.value.emergencyCountdownS,
      baseSettings.emergencyCountdownS + 15,
    );
    await closeSettingsPage(tester);

    await reveal(tester, SettingsScreen, find.text('Light'));
    await tester.tap(find.text('Light'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(store.value.theme, ThemeChoice.light);
    expect(
      Theme.of(tester.element(find.text('Light'))).brightness,
      Brightness.light,
    );
  });

  testWidgets('overview shows cane status and the pad test drives all motors', (
    tester,
  ) async {
    final c = makeController();
    walk(c, const Duration(seconds: 2));
    c.sim!.sensorPowered = false;
    walk(c, const Duration(seconds: 3));
    await pumpPhone(tester, c, tab: 1);
    expect(find.text('Not connected'), findsOneWidget);
    expect(find.text('Connect'), findsOneWidget);
    expect(find.textContaining('Camera only.'), findsOneWidget);
    expect(find.text('Cane battery'), findsOneWidget);
    expect(find.text('64%'), findsOneWidget);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await reveal(tester, SettingsScreen, find.text('Tests and demo'));
    await tester.tap(find.text('Tests and demo'));
    await tester.pumpAndSettle();
    await reveal(tester, CaneToolsScreen, find.text('All'));
    await tester.tap(find.text('All'));
    await tester.pump();
    final pad = c.sim!.pad!;
    expect([pad.left, pad.center, pad.right], [255, 255, 255]);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('shared battery uses the remaining gauge when one is unknown', (
    tester,
  ) async {
    final c = makeController();
    c.sim!.sensorBatteryPercent = 255;
    walk(c, const Duration(seconds: 3));
    await pumpPhone(tester, c, tab: 1);
    expect(tester.takeException(), isNull);
    expect(find.text('Cane battery'), findsOneWidget);
    expect(find.text('64%'), findsOneWidget);
  });

  testWidgets('shared battery uses the lower reading and warns when low', (
    tester,
  ) async {
    final c = makeController();
    c.sim!.sensorBatteryPercent = 80;
    c.sim!.cameraBatteryPercent = 12;
    walk(c, const Duration(seconds: 3));
    await pumpPhone(tester, c, tab: 1);
    expect(find.text('Cane battery'), findsOneWidget);
    expect(find.text('12%'), findsOneWidget);
    expect(find.text('Low battery'), findsOneWidget);
    expect(find.text('80%'), findsNothing);
  });

  testWidgets('battery is unavailable when both gauges are missing', (
    tester,
  ) async {
    final c = makeController();
    c.sim!.sensorBatteryPercent = 255;
    c.sim!.cameraBatteryPercent = 255;
    walk(c, const Duration(seconds: 3));
    await pumpPhone(tester, c, tab: 1);
    expect(find.text('Unavailable'), findsOneWidget);
    expect(find.text('0%'), findsNothing);
  });

  testWidgets(
    'pairing saves camera Wi-Fi explicitly and can forget the sensor',
    (tester) async {
      final pairings = MemoryPairingStore();
      final sensor = FakeSensorLink();
      final camera = FakeCameraLink();
      addTearDown(sensor.dispose);
      addTearDown(camera.dispose);
      const paired = CanePairing(sensorDeviceId: 'AA:BB');
      final c = AppController(
        store: MemorySettingsStore(baseSettings),
        services: Services(
          pairingStore: pairings,
          sensorLink: (_) => sensor,
          cameraLink: (_) => camera,
        ),
        settings: baseSettings.copyWith(demoMode: false),
        pairing: paired,
        autoTick: false,
      );
      await pumpPhone(tester, c, tab: 2);
      expect(find.text('Not set'), findsOneWidget);
      await openSettingsPage(tester, 'Cane setup');
      await reveal(tester, SettingsPage, find.text('Save camera Wi-Fi'));
      expect(
        find.text('Enter camera Wi-Fi name and password.'),
        findsOneWidget,
      );

      Finder field(String label) => find.widgetWithText(TextField, label);
      await tester.enterText(
        field('Camera unit Wi-Fi name'),
        'Naedim-Camera-7F3A',
      );
      await tester.enterText(field('Camera unit Wi-Fi password'), 'naedim');
      await tester.pump();
      expect(find.text('Password must be 12–63 characters.'), findsOneWidget);
      await tester.tap(find.text('Save camera Wi-Fi'));
      await tester.pump();
      expect(c.pairing, paired);

      await tester.enterText(
        field('Camera unit Wi-Fi password'),
        'correct-horse-9',
      );
      await tester.pump();
      expect(find.text('Not saved yet.'), findsOneWidget);
      expect(c.pairing, paired);
      await tester.tap(find.text('Save camera Wi-Fi'));
      await tester.pump();
      expect(pairings.value.cameraSsid, 'Naedim-Camera-7F3A');
      expect(pairings.value.cameraPassphrase, 'correct-horse-9');
      expect(pairings.value.sensorDeviceId, 'AA:BB');

      const other = CanePairing(
        cameraSsid: 'Naedim-Camera-0001',
        cameraPassphrase: 'another-password',
      );
      await tester.enterText(
        field('Setup code, if your cane came with one'),
        other.setupCode,
      );
      await tester.pump();
      expect(find.text('Naedim-Camera-0001'), findsOneWidget);
      expect(pairings.value.cameraSsid, 'Naedim-Camera-7F3A');

      await reveal(tester, SettingsPage, find.text('Forget this sensor unit'));
      await tester.tap(find.text('Forget this sensor unit'));
      await tester.pump();
      expect(pairings.value.sensorDeviceId, isNull);
      expect(find.text('Forget this sensor unit'), findsNothing);
      expect(find.textContaining('first nearby sensor unit'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Cane tab reports faults on connected units', (tester) async {
    final c = makeController();
    c.sim!.padDead = true;
    c.engine.start();
    walkUntil(c, () => c.engine.padRoute == PadRouteState.failed);
    walk(c, const Duration(milliseconds: 300));
    await pumpPhone(tester, c, tab: 1);
    expect(find.textContaining('Pad not responding'), findsOneWidget);
    expect(find.text('Connected'), findsNWidgets(2));
  });

  testWidgets('emergency takeover appears above an open settings sub-page', (
    tester,
  ) async {
    final c = makeController();
    walk(c, const Duration(seconds: 1));
    await pumpPhone(tester, c, tab: 2);
    await openSettingsPage(tester, 'Alerts');
    expect(find.byType(SettingsPage), findsOneWidget);

    c.engine.triggerEmergency(EmergencyReason.possibleFall);
    await tester.pump();
    expect(find.text("I'm okay"), findsOneWidget);
    expect(find.byType(SettingsPage), findsNothing);

    // Test classic Back, predictive Back, Escape, and Tab during the countdown.
    await tester.binding.handlePopRoute();
    await tester.pump();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const codec = StandardMethodCodec();
    await messenger.handlePlatformMessage(
      'flutter/backgesture',
      codec.encodeMethodCall(
        const MethodCall('startBackGesture', {
          'touchOffset': [10.0, 200.0],
          'progress': 0.0,
          'swipeEdge': 0,
        }),
      ),
      (_) {},
    );
    await messenger.handlePlatformMessage(
      'flutter/backgesture',
      codec.encodeMethodCall(const MethodCall('commitBackGesture')),
      (_) {},
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    final focused = FocusManager.instance.primaryFocus;
    if (focused?.context != null) {
      expect(
        focused!.context!.findAncestorWidgetOfExactType<SettingsPage>(),
        isNull,
      );
    }
    expect(c.engine.emergency, isNot(isA<NoEmergency>()));
    expect(find.text("I'm okay"), findsOneWidget);
    expect(find.byType(SettingsPage, skipOffstage: false), findsOneWidget);

    await tester.tap(find.text("I'm okay"));
    await tester.pump();
    expect(c.engine.emergency, isA<NoEmergency>());
    expect(find.byType(SettingsPage), findsOneWidget);
  });

  testWidgets('emergency summary reflects phone number and fall detection', (
    tester,
  ) async {
    final nameOnly = makeController(
      settings: baseSettings.copyWith(
        emergencyContactName: 'Mina',
        emergencyContactPhone: '',
      ),
    );
    await pumpPhone(tester, nameOnly, tab: 2);
    expect(find.text('Not set · Fall 30 s'), findsOneWidget);

    final phoneOnly = makeController(
      settings: baseSettings.copyWith(
        emergencyContactName: '',
        emergencyContactPhone: '+82 10 5550 0142',
        fallDetection: false,
      ),
    );
    await pumpPhone(tester, phoneOnly, tab: 2);
    expect(find.text('+82 10 5550 0142'), findsOneWidget);
  });

  testWidgets('switching the demo cane off without hardware keeps the demo', (
    tester,
  ) async {
    final c = makeController();
    await pumpPhone(tester, c, tab: 2);
    await openSettingsPage(tester, 'Cane setup');
    final demo = find.widgetWithText(SwitchRow, 'Use the demo cane');
    await reveal(tester, SettingsPage, demo);
    await tester.tap(demo);
    await tester.pump();
    expect(c.sim, isNotNull);
    expect(tester.widget<SwitchRow>(demo).value, isTrue);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('Guide opens Overview and Settings and comes back', (
    tester,
  ) async {
    final c = makeController();
    walk(c, const Duration(seconds: 2));
    await pumpPhone(tester, c);

    await tester.tap(find.text('Connected'));
    await tester.pumpAndSettle();
    expect(find.text('Overview'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Start guidance'), findsOneWidget);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Start guidance'), findsOneWidget);
  });
}
