import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:naedim/app/controller.dart';
import 'package:naedim/core/guidance/engine.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/core/perception/detection.dart';
import 'package:naedim/core/perception/motion.dart';
import 'package:naedim/core/protocol/imu_sample.dart';
import 'package:naedim/l10n/copy.dart';
import 'package:naedim/ui/screens/cane_tools_screen.dart';
import 'package:naedim/ui/screens/settings_screen.dart';
import 'package:naedim/ui/widgets/motion_status.dart';

import '../support/fakes.dart';
import '../support/shots.dart';

const _labels = {
  AppLanguage.en: [
    'Motion unknown',
    'Stationary',
    'Moving',
    'Sweeping',
    'Wide sweep',
  ],
  AppLanguage.ko: ['움직임 알 수 없음', '가만히 있음', '움직임', '휘두르는 중', '넓게 휘두르는 중'],
};

class _FixedMotion extends Fake implements GuidanceEngine {
  _FixedMotion(this.motion);
  @override
  final MotionEstimate motion;
  @override
  bool get lookingAhead => false;
}

void main() {
  setUpAll(loadFonts);

  Future<void> openTools(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    await reveal(tester, SettingsScreen, find.byIcon(Icons.science_outlined));
    await tester.tap(find.byIcon(Icons.science_outlined));
    await tester.pumpAndSettle();
  }

  Finder status(String text) =>
      find.descendant(of: find.byType(MotionStatus), matching: find.text(text));

  String spoken(WidgetTester tester) =>
      tester.getSemantics(find.byType(MotionStatus)).label;

  for (final language in AppLanguage.values) {
    testWidgets('Guide names every motion state in ${language.name}', (
      tester,
    ) async {
      final c = makeController(
        settings: baseSettings.copyWith(language: language),
      );
      addTearDown(c.dispose);
      await pumpPhone(tester, c);
      final theme = Theme.of(tester.element(find.byType(Scaffold).first));
      final locale = tester.widget<MaterialApp>(find.byType(MaterialApp));
      for (final state in MotionState.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            locale: locale.locale,
            supportedLocales: locale.supportedLocales,
            localizationsDelegates: locale.localizationsDelegates,
            home: Scaffold(
              body: MotionStatus(engine: _FixedMotion(MotionEstimate(state))),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final label = _labels[language]![state.index];
        expect(status(label), findsOneWidget);
        expect(label, isNot(copyFor(language).stop));
      }
    });

    testWidgets(
      'Guide follows a sweep and its look-ahead in ${language.name}',
      (tester) async {
        final handle = tester.ensureSemantics();
        final ko = language == AppLanguage.ko;
        final c = makeController(
          settings: baseSettings.copyWith(language: language),
        );
        addTearDown(c.dispose);
        await pumpPhone(tester, c);
        expect(find.byType(MotionStatus), findsNothing);

        // Keep guidance paused to exercise independent motion updates.
        walkUntil(c, () => c.engine.motion.state == MotionState.sweeping);
        walk(c, const Duration(seconds: 8));
        await tester.pump();
        expect(c.engine.motion.cycleDeg, isNotNull);
        expect(c.engine.motion.baselineDeg, isNotNull);
        expect(status(ko ? '휘두르는 중' : 'Sweeping'), findsOneWidget);
        expect(
          spoken(tester),
          ko ? '지팡이 움직임. 휘두르는 중' : 'Cane motion. Sweeping',
        );

        c.engine.start();
        c.sim!.sweepAmplitudeDeg = 45;
        walkUntil(c, () => c.engine.lookingAhead);
        await tester.pump();
        expect(
          status(ko ? '넓게 휘두르는 중 · 앞을 살펴보는 중' : 'Wide sweep · Looking ahead'),
          findsOneWidget,
        );
        expect(
          tester
              .getSemantics(find.byType(MotionStatus))
              .getSemanticsData()
              .flagsCollection
              .isLiveRegion,
          isFalse,
        );
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      },
    );

    testWidgets('motion fits at 2x text in ${language.name}', (tester) async {
      final c = makeController(
        settings: baseSettings.copyWith(
          language: language,
          sweepCalibration: const SweepCalibration(usualDeg: 28, wideDeg: 60),
        ),
      );
      addTearDown(c.dispose);
      walk(c, const Duration(seconds: 12));
      c.engine.start();
      c.sim!.sweepAmplitudeDeg = 45;
      walkUntil(c, () => c.engine.lookingAhead);
      await pumpPhone(tester, c, textScale: 2);
      expect(find.byType(MotionStatus), findsOneWidget);
      expect(tester.takeException(), isNull);
      await openTools(tester);
      for (final text
          in language == AppLanguage.ko
              ? ['넓게 휘두르는 중 · 앞을 살펴보는 중', '보정 시작', '보정 지우기']
              : [
                  'Wide sweep · Looking ahead',
                  'Start calibration',
                  'Forget calibration',
                ]) {
        await reveal(tester, CaneToolsScreen, find.text(text));
        expect(find.text(text).hitTestable(), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final language in AppLanguage.values) {
    for (final size in const [phone, Size(360, 800)]) {
      testWidgets(
        'motion stays visible below the headline in ${language.name} $size',
        (tester) async {
          final c = makeController(
            settings: baseSettings.copyWith(language: language),
          );
          addTearDown(c.dispose);
          walk(c, const Duration(seconds: 12));
          await pumpPhone(tester, c);
          tester.view.physicalSize = size * 3;
          await tester.pump();
          void inView(String headline) {
            final motion = tester.getRect(find.byType(MotionStatus));
            final view = tester.getRect(find.byType(SingleChildScrollView));
            expect(motion.bottom, lessThanOrEqualTo(view.bottom));
            expect(
              tester.getRect(find.text(headline)).bottom,
              lessThanOrEqualTo(motion.top),
            );
          }

          inView(copyFor(language).paused);
          c.engine.start();
          c.sim!.sweepAmplitudeDeg = 45;
          walkUntil(c, () => c.engine.lookingAhead);
          await tester.pump();
          inView(copyFor(language).clear);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('Guide hides motion when the sensor unit is lost', (
    tester,
  ) async {
    final c = makeController();
    addTearDown(c.dispose);
    walk(c, const Duration(seconds: 3));
    await pumpPhone(tester, c);
    expect(find.byType(MotionStatus), findsOneWidget);
    c.sim!.sensorPowered = false;
    walk(c, const Duration(seconds: 3));
    await tester.pump();
    expect(find.byType(MotionStatus), findsNothing);
  });

  testWidgets('Cane tools shows live motion and the readings behind it', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final c = makeController();
    addTearDown(c.dispose);
    walk(c, const Duration(seconds: 12));
    await pumpPhone(tester, c);
    await openTools(tester);
    await reveal(tester, CaneToolsScreen, find.byType(SweepReadings));
    final engine = c.engine;
    expect(status('Sweeping'), findsOneWidget);
    expect(spoken(tester), 'Cane motion. Sweeping');
    bool live() => tester
        .getSemantics(find.byType(MotionStatus))
        .getSemanticsData()
        .flagsCollection
        .isLiveRegion;
    expect(live(), isTrue);
    final stroke = engine.lastStroke!;
    for (final label in [
      'Heading: ${engine.lastImu!.headingDeg.toStringAsFixed(1)}°',
      'Gyro: ${engine.lastImu!.gyroDps.toStringAsFixed(1)}°/s',
      'Sweep offset: ${engine.sweepOffsetDeg!.toStringAsFixed(1)}°',
      'Last stroke: ${stroke.amplitudeDeg.toStringAsFixed(1)}° · '
          '${stroke.durationMs.round()} ms · valid',
      'Sweep width: ${engine.motion.cycleDeg!.toStringAsFixed(1)}°',
      'Baseline: ${engine.baselineDeg!.toStringAsFixed(1)}°',
      'Wide threshold: ${engine.wideThresholdDeg.toStringAsFixed(1)}°',
      'IMU samples: ${engine.imuCount}',
      'IMU gaps: ${engine.imuGapCount}',
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }

    engine.startSweepCalibration();
    await tester.pump();
    expect(live(), isFalse);
    handle.dispose();
  });

  for (final phone in [false, true]) {
    testWidgets(
      'Cane tools ${phone ? 'shows no crop on a phone' : 'outlines the crop on a fisheye'} picture',
      (tester) async {
        late FakeCameraLink camera;
        final c = makeController(
          settings: baseSettings.copyWith(demoMode: false),
          services: Services(
            sensorLink: (_) => FakeSensorLink(),
            cameraLink: (_) => camera = FakeCameraLink(),
            phoneCameraLink: (_) => camera = FakeCameraLink(),
          ),
        );
        if (phone) c.selectPhoneCamera(true);
        final picture = img.encodeJpg(img.Image(width: 32, height: 24));
        camera.frame.add(CameraFrame(seq: 1, jpeg: picture));
        await pumpPhone(tester, c);
        await openTools(tester);
        await reveal(tester, CaneToolsScreen, find.byType(Image));
        final overlay = find.descendant(
          of: find
              .ancestor(of: find.byType(Image), matching: find.byType(Stack))
              .first,
          matching: find.byType(CustomPaint),
        );
        final size = tester.getSize(overlay);
        const crop = GuidanceEngine.streamCrop;
        final outline = Rect.fromLTRB(
          crop.left * size.width,
          crop.top * size.height,
          crop.right * size.width,
          crop.bottom * size.height,
        );
        final dashes = paints
          ..something((method, arguments) {
            if (method != #drawPath) return false;
            final bounds = (arguments.first as Path).getBounds();
            return (bounds.topLeft - outline.topLeft).distance < 12 &&
                (bounds.bottomRight - outline.bottomRight).distance < 12;
          });
        expect(overlay, phone ? isNot(dashes) : dashes);
        await tester.pumpWidget(const SizedBox());
        c.dispose();
      },
    );
  }

  testWidgets('Cane tools never shows an old orientation as live', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final sensor = FakeSensorLink();
    final c = makeController(
      settings: baseSettings.copyWith(demoMode: false),
      services: Services(
        sensorLink: (_) => sensor,
        cameraLink: (_) => FakeCameraLink(),
      ),
    );
    sensor.imu.add(
      const ImuSample(
        seq: 1,
        pitchDeg: 0,
        rollDeg: 0,
        headingDeg: 123,
        accelG: (0, 0, 1),
        gyroDps: 5,
      ),
    );
    await pumpPhone(tester, c);
    await openTools(tester);
    await reveal(tester, CaneToolsScreen, find.byType(SweepReadings));
    expect(find.bySemanticsLabel('Heading: 123.0°'), findsOneWidget);
    for (var i = 0; i < 40; i++) {
      c.tick(const Duration(milliseconds: 50));
      sensor.tof.add(tof(i));
    }
    await tester.pump();
    expect(status('Motion unknown'), findsOneWidget);
    for (final name in ['Heading', 'Gyro', 'Sweep offset', 'Last stroke']) {
      expect(find.bySemanticsLabel('$name: No reading'), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox());
    c.dispose();
    handle.dispose();
  });
}
