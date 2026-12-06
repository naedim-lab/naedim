import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/app/app.dart';
import 'package:naedim/app/controller.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/ui/screens/settings_screen.dart';

import 'repo.dart';

const phone = Size(390, 844);
const _safeTop = 50.0;
const _safeBottom = 30.0;

/// Load app fonts so golden tests render glyphs instead of boxes.
Future<void> loadFonts() async {
  final text = FontLoader('Atkinson')
    ..addFont(_file('assets/fonts/AtkinsonHyperlegibleNext.ttf'));
  await text.load();
  final korean = FontLoader('NotoSansKR')
    ..addFont(_file('assets/fonts/NotoSansKR.ttf'));
  await korean.load();
  final mono = FontLoader('AtkinsonMono')
    ..addFont(_file('assets/fonts/AtkinsonHyperlegibleMono.ttf'));
  await mono.load();
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    final icons = FontLoader('MaterialIcons')
      ..addFont(
        _file(
          '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        ),
      );
    await icons.load();
  }
}

Future<ByteData> _file(String path) async =>
    ByteData.sublistView(await File(path).readAsBytes());

const baseSettings = CaneSettings(
  onboarded: true,
  emergencyContactName: 'Mina',
  emergencyContactPhone: '+82 10 5550 0142',
);

AppController makeController({
  CaneSettings settings = baseSettings,
  Services? services,
}) => AppController(
  store: MemorySettingsStore(settings),
  services: services ?? Services(),
  settings: settings,
  autoTick: false,
  wallClock: () => DateTime(2026, 10, 14, 9, 41),
);

void walk(AppController c, Duration span) {
  const step = Duration(milliseconds: 50);
  for (var t = Duration.zero; t < span; t += step) {
    c.tick(step);
  }
}

void walkUntil(
  AppController c,
  bool Function() test, {
  Duration limit = const Duration(seconds: 90),
}) {
  const step = Duration(milliseconds: 50);
  for (var t = Duration.zero; !test(); t += step) {
    if (t > limit) throw StateError('walkUntil: condition never held');
    c.tick(step);
  }
}

final _boundary = GlobalKey();

Future<void> pumpPhone(
  WidgetTester tester,
  AppController controller, {
  Brightness brightness = Brightness.dark,
  double textScale = 1,
  int tab = 0,
  bool disableAnimations = true,
}) async {
  tester.view.physicalSize = phone * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

  final dark = brightness == Brightness.dark;
  final ink = dark ? const Color(0xFFF5F6FA) : const Color(0xFF0C0E1A);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _boundary,
      child: MediaQuery(
        data: MediaQueryData(
          size: phone,
          devicePixelRatio: 3,
          platformBrightness: brightness,
          padding: const EdgeInsets.only(top: _safeTop, bottom: _safeBottom),
          viewPadding: const EdgeInsets.only(
            top: _safeTop,
            bottom: _safeBottom,
          ),
          textScaler: TextScaler.linear(textScale),
          disableAnimations: disableAnimations,
        ),
        child: Stack(
          textDirection: TextDirection.ltr,
          children: [
            NaedimApp(
              key: ValueKey(controller),
              controller: controller,
              initialTab: tab,
            ),
            IgnorePointer(child: _Chrome(ink: ink)),
          ],
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

class _Chrome extends StatelessWidget {
  const _Chrome({required this.ink});
  final Color ink;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: ExcludeSemantics(
      child: Stack(
        children: [
          Positioned(
            top: 16,
            left: 34,
            child: Text(
              '9:41',
              style: TextStyle(
                fontFamily: 'Atkinson',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                fontVariations: const [ui.FontVariation.weight(700)],
                color: ink,
                decoration: TextDecoration.none,
              ),
            ),
          ),
          Positioned(
            top: 16,
            right: 30,
            child: Row(
              children: [
                Icon(Icons.signal_cellular_alt_rounded, size: 18, color: ink),
                const SizedBox(width: 5),
                Icon(Icons.bluetooth_rounded, size: 17, color: ink),
                const SizedBox(width: 5),
                Icon(Icons.battery_full_rounded, size: 20, color: ink),
              ],
            ),
          ),
          Positioned(
            bottom: 8,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 134,
                height: 5,
                decoration: BoxDecoration(
                  color: ink,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> shoot(WidgetTester tester, String name) async {
  await tester.pump();
  final boundary =
      _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 3);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = outFile('screenshots/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> reveal(WidgetTester tester, Type screen, Finder target) async {
  final list = find
      .descendant(of: find.byType(screen), matching: find.byType(Scrollable))
      .first;
  await tester.scrollUntilVisible(target, 200, scrollable: list);
  await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
  await tester.pump(const Duration(milliseconds: 200));
}

Future<void> openSettingsPage(WidgetTester tester, String title) async {
  final row = find.descendant(
    of: find.byType(SettingsScreen),
    matching: find.text(title),
  );
  await reveal(tester, SettingsScreen, row);
  await tester.tap(row);
  await tester.pumpAndSettle();
}

Future<void> closeSettingsPage(WidgetTester tester) async {
  // Find the control by type so translated tooltips are supported.
  await tester.tap(find.byType(BackButton));
  await tester.pumpAndSettle();
}
