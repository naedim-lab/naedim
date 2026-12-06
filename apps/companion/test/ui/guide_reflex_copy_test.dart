import 'dart:typed_data';

import 'package:naedim/core/perception/geometry.dart';
import 'package:naedim/core/perception/tof_analyzer.dart';
import 'package:naedim/core/protocol/imu_sample.dart';

import 'package:naedim/core/model/events.dart';
import 'package:naedim/core/model/hazard.dart';
import 'package:naedim/core/perception/detection.dart';
import 'package:naedim/core/protocol/haptic_command.dart';
import 'package:naedim/core/protocol/tof_frame.dart';
import 'package:naedim/ui/field_view.dart';
import 'package:naedim/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/app/controller.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/l10n/copy.dart';

import '../support/fakes.dart';
import '../support/shots.dart';

/// Project a flat floor at the given pitch, with returns only in selected cells.
TofFrame floorFrame(
  CaneGeometry geometry,
  double pitchDeg, {
  int seq = 0,
  bool Function(int col, bool behind) keep = _all,
}) {
  const cols = 8, rows = 8;
  final zones = Uint8List(cols * rows);
  for (var r = 0; r < rows; r++) {
    for (var col = 0; col < cols; col++) {
      final dir = rayDirection(
        azimuthDeg: ((col + 0.5) / cols - 0.5) * geometry.tofHFovDeg,
        elevationDeg: (0.5 - (r + 0.5) / rows) * geometry.tofVFovDeg,
        pitchDeg: pitchDeg,
      );
      if (dir.z >= -0.02) continue;
      final ground = geometry.sensorHeightM / -dir.z;
      if (ground > geometry.tofMaxRangeM) continue;
      if (keep(col, dir.y * ground <= 0.05)) {
        zones[r * cols + col] = TofFrame.encodeRange(ground);
      }
    }
  }
  return TofFrame(seq: seq & 255, cols: cols, rows: rows, zones: zones);
}

bool _all(int col, bool behind) => true;

void main() {
  setUpAll(loadFonts);

  testWidgets('paused guide says the cane does not vibrate on its own', (
    tester,
  ) async {
    final c = makeController();
    walk(c, const Duration(seconds: 2));
    await pumpPhone(tester, c);
    expect(find.text('The cane does not vibrate on its own.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  for (final language in AppLanguage.values) {
    testWidgets(
      'offline status avoids promising vibration in ${language.name}',
      (tester) async {
        final c = makeController(
          settings: CaneSettings(
            onboarded: true,
            demoMode: false,
            language: language,
          ),
          services: Services(
            sensorLink: (_) => FakeSensorLink(),
            cameraLink: (_) => FakeCameraLink(),
          ),
        );
        await pumpPhone(tester, c, tab: 1);
        expect(
          find.textContaining(
            language == AppLanguage.en
                ? 'The cane does not vibrate on its own.'
                : '지팡이는 스스로 진동하지 않아요.',
          ),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
        c.dispose();
      },
    );
  }
  testWidgets('camera-only field never announces a clear zone', (tester) async {
    final c = makeController();
    c.sim!.sensorPowered = false;
    c.engine.start();
    walk(c, const Duration(seconds: 2));
    await pumpPhone(tester, c);
    final field = tester.getSemantics(find.byType(FieldView)).label;
    expect(field, contains('ground unchecked'));
    expect(field.toLowerCase(), isNot(contains('clear')));
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('partial ground evidence only marks checked zones clear', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(CaneColors.dark),
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: FieldView(
            hazards: const [],
            haptics: HapticCommand.silent,
            settings: baseSettings,
            active: true,
            checkedZones: const {Zone.center},
            padActive: true,
          ),
        ),
      ),
    );
    final field = tester.getSemantics(find.byType(FieldView)).label;
    expect(field, contains('Ahead clear.'));
    expect(field, contains('Left: no obstacle recognized; ground unchecked.'));
    expect(field, contains('Right: no obstacle recognized; ground unchecked.'));
  });

  testWidgets(
    'all-motor stop alarm describes pad state separately from hazard',
    (tester) async {
      const hazard = Hazard(
        id: 1,
        kind: HazardKind.dropOff,
        label: 'drop-off',
        severity: Severity.danger,
        zone: Zone.center,
        distanceM: 1.5,
        bearingDeg: 0,
        closingSpeedMps: 0,
        source: HazardSource.tof,
        distanceIsEstimate: false,
        firstSeen: Duration.zero,
      );
      const alarm = HapticCommand(
        left: 255,
        center: 255,
        right: 255,
        pattern: HapticPattern.alarm,
        ttl: Duration(milliseconds: 600),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(CaneColors.dark),
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: FieldView(
              hazards: const [hazard],
              haptics: alarm,
              settings: baseSettings,
              active: true,
              checkedZones: const {Zone.left, Zone.center, Zone.right},
              padActive: true,
            ),
          ),
        ),
      );
      final field = tester.getSemantics(find.byType(FieldView)).label;
      expect(field, contains('Ahead: drop-off'));
      expect(
        field,
        contains('Stop vibration requested on all three pad motors.'),
      );
    },
  );

  testWidgets('Stop is accessible and the canvas updates in the same frame', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final c = makeController();
    addTearDown(c.dispose);
    walk(c, const Duration(seconds: 1));
    c.engine.start();
    walkUntil(c, () => c.engine.primary?.severity == Severity.warning);
    await pumpPhone(tester, c);
    void expectPaintedStage(GuideStage stage) {
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, stage.bg);
      final bodyBox = tester.widget<ColoredBox>(
        find
            .descendant(
              of: find.byType(Scaffold),
              matching: find.byType(ColoredBox),
            )
            .first,
      );
      expect(bodyBox.color, stage.bg);
    }

    expectPaintedStage(CaneColors.dark.stage(GuideTone.caution));

    walkUntil(
      c,
      () =>
          c.engine.primary?.severity == Severity.danger &&
          c.engine.primary?.kind == HazardKind.dropOff,
    );
    // Check body, dock, selected pill, and foreground after one frame.
    await tester.pump();
    expectPaintedStage(CaneColors.dark.stage(GuideTone.stop));
    expect(
      find.bySemanticsLabel(RegExp(r'^Stop\. Drop-off ahead')),
      findsOneWidget,
    );

    c.engine.pause();
    await tester.pump();
    expectPaintedStage(CaneColors.dark.stage(GuideTone.neutral));
    handle.dispose();
  });

  test('partial ToF ground marks only the zones it reached as checked', () {
    const geometry = CaneGeometry();
    const analyzer = TofAnalyzer(geometry: geometry);
    // At this pitch, the bottom row looks behind the walker.
    const pitch = -75.0;
    var behind = 0;
    // Only the centre columns contain ground ahead. Every column has ground behind.
    final partial = analyzer.analyze(
      floorFrame(
        geometry,
        pitch,
        keep: (col, isBehind) {
          if (isBehind) behind++;
          return isBehind || col == 3 || col == 4;
        },
      ),
      pitchDeg: pitch,
    );
    expect(behind, greaterThan(0), reason: 'frame must include returns behind');
    expect(partial.checkedZones, {Zone.center});
    expect(partial.observations, isEmpty);

    final onlyBehind = analyzer.analyze(
      floorFrame(geometry, pitch, keep: (_, isBehind) => isBehind),
      pitchDeg: pitch,
    );
    expect(onlyBehind.checkedZones, isEmpty);
    expect(onlyBehind.pathGroundSeen, isFalse);

    final sideOnly = analyzer.analyze(
      floorFrame(
        geometry,
        -20,
        keep: (col, isBehind) => !isBehind && (col == 0 || col == 7),
      ),
      pitchDeg: -20,
    );
    expect(sideOnly.checkedZones, isNot(contains(Zone.center)));
    expect(sideOnly.pathGroundSeen, isFalse);
  });

  testWidgets('stale ground on a connected link stops showing Path clear', (
    tester,
  ) async {
    final sensor = FakeSensorLink();
    final services = Services(
      sensorLink: (_) => sensor,
      cameraLink: (_) => FakeCameraLink(),
    );
    final c = makeController(
      settings: baseSettings.copyWith(demoMode: false),
      services: services,
    );
    c.engine.start();
    var seq = 0;
    void step({required bool tofFrames}) {
      sensor.imu.add(
        ImuSample(
          seq: seq & 255,
          pitchDeg: -20,
          rollDeg: 0,
          headingDeg: 0,
          accelG: (0, 0, 1),
          gyroDps: 0,
        ),
      );
      if (tofFrames) {
        sensor.tof.add(floorFrame(services.hardwareGeometry, -20, seq: seq));
      }
      seq++;
      c.tick(const Duration(milliseconds: 50));
    }

    for (var i = 0; i < 10; i++) {
      step(tofFrames: true);
    }
    await pumpPhone(tester, c);
    expect(c.engine.tofFresh, isTrue);
    expect(find.text('Path clear'), findsOneWidget);

    // Keep BLE and IMU active while ToF goes stale.
    for (var i = 0; i < 8; i++) {
      step(tofFrames: false);
    }
    await tester.pump();
    expect(c.engine.tofFresh, isFalse);
    expect(find.text('Path clear'), findsNothing);
    final field = tester.getSemantics(find.byType(FieldView)).label;
    expect(field.toLowerCase(), isNot(contains('clear')));
    expect(c.engine.describeScene().toLowerCase(), isNot(contains('clear')));
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  test('ToF timeout on a connected link clears coasting drop-offs', () async {
    final detector = ScriptedDetector();
    final rig = Rig(detector: detector);
    rig.engine.start();
    TofFrame dropFrame(int seq) {
      final zones = Uint8List(64);
      for (var col = 0; col < 8; col++) {
        // Row 7 sees near ground at 1.74 m. Row 6 sees a drop-off at 3.0 m.
        zones[7 * 8 + col] = 87;
        zones[6 * 8 + col] = 150;
      }
      return TofFrame(seq: seq & 255, cols: 8, rows: 8, zones: zones);
    }

    CameraFrame pic(int seq) => CameraFrame(seq: seq, jpeg: Uint8List(4));

    await rig.run(
      const Duration(milliseconds: 500),
      tofFeed: dropFrame,
      frameFeed: pic,
    );
    expect(rig.engine.hazards.any((h) => h.kind == HazardKind.dropOff), isTrue);

    // Keep BLE and the camera active while ToF goes stale.
    await rig.run(const Duration(milliseconds: 1700), frameFeed: pic);
    expect(rig.engine.mode, GuidanceMode.cameraOnly);
    expect(
      rig.engine.hazards.where((h) => h.kind == HazardKind.dropOff),
      isEmpty,
    );
  });
}
