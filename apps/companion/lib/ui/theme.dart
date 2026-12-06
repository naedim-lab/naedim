import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/model/hazard.dart';

@immutable
class CaneColors extends ThemeExtension<CaneColors> {
  const CaneColors({
    required this.brightness,
    required this.bg,
    required this.surface,
    required this.raised,
    required this.raisedEdge,
    required this.outline,
    required this.control,
    required this.ink,
    required this.inkMuted,
    required this.accent,
    required this.accentEdge,
    required this.onAccent,
    required this.accentInk,
    required this.caution,
    required this.onCaution,
    required this.cautionInk,
    required this.danger,
    required this.dangerEdge,
    required this.onDanger,
    required this.dangerInk,
    required this.dangerSoft,
    required this.dangerSoftEdge,
    required this.clearStage,
    required this.onClearStage,
    required this.clearStageMuted,
    required this.cautionStageMuted,
    required this.stopStage,
    required this.onStopStage,
    required this.stopStageMuted,
  });

  final Brightness brightness;

  final Color bg;

  final Color surface;

  final Color raised;

  final Color raisedEdge;

  final Color outline;

  final Color control;
  final Color ink;
  final Color inkMuted;

  final Color accent;
  final Color accentEdge;

  final Color onAccent;

  final Color accentInk;

  final Color caution;
  final Color onCaution;
  final Color cautionInk;
  final Color danger;
  final Color dangerEdge;
  final Color onDanger;
  final Color dangerInk;

  final Color dangerSoft;
  final Color dangerSoftEdge;

  final Color clearStage;
  final Color onClearStage;
  final Color clearStageMuted;
  final Color cautionStageMuted;

  final Color stopStage;
  final Color onStopStage;
  final Color stopStageMuted;

  bool get isDark => brightness == Brightness.dark;

  static const key = Color(0xFF3A46B2);

  static const light = CaneColors(
    brightness: Brightness.light,
    bg: Color(0xFFF2F3FA),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFE3E5F2),
    raisedEdge: Color(0xFFBFC3DC),
    outline: Color(0xFFD3D6E6),
    control: Color(0xFF676C8C),
    ink: Color(0xFF0A0C24),
    inkMuted: Color(0xFF393D5C),
    accent: key,
    accentEdge: Color(0xFF222A7A),
    onAccent: Color(0xFFFFFFFF),
    accentInk: Color(0xFF2E389A),
    caution: Color(0xFFFFC20E),
    onCaution: Color(0xFF231800),
    cautionInk: Color(0xFF5A3A00),
    danger: Color(0xFFA41D0D),
    dangerEdge: Color(0xFF5E0F05),
    onDanger: Color(0xFFFFFFFF),
    dangerInk: Color(0xFF8A1608),
    dangerSoft: Color(0xFFFBE2DD),
    dangerSoftEdge: Color(0xFFE9B3A9),
    clearStage: Color(0xFF1E5B39),
    onClearStage: Color(0xFFFFFFFF),
    clearStageMuted: Color(0xFFE8F5EC),
    cautionStageMuted: Color(0xFF402E00),
    stopStage: Color(0xFFA41D0D),
    onStopStage: Color(0xFFFFFFFF),
    stopStageMuted: Color(0xFFFFF4F2),
  );

  static const dark = CaneColors(
    brightness: Brightness.dark,
    bg: Color(0xFF0C0E2B),
    surface: Color(0xFF161A40),
    raised: Color(0xFF232858),
    raisedEdge: Color(0xFF070920),
    outline: Color(0xFF2E3366),
    control: Color(0xFF8A90C0),
    ink: Color(0xFFF2F3FF),
    inkMuted: Color(0xFFC3C7E6),
    accent: key,
    accentEdge: Color(0xFF1C2268),
    onAccent: Color(0xFFFFFFFF),
    accentInk: Color(0xFFB8BEFF),
    caution: Color(0xFFFFC20E),
    onCaution: Color(0xFF231800),
    cautionInk: Color(0xFFFFC94A),
    danger: Color(0xFFFF8B7B),
    dangerEdge: Color(0xFFA9443A),
    onDanger: Color(0xFF2A0703),
    dangerInk: Color(0xFFFFA396),
    dangerSoft: Color(0xFF3D1626),
    dangerSoftEdge: Color(0xFF1E0912),
    clearStage: Color(0xFF164A2E),
    onClearStage: Color(0xFFFFFFFF),
    clearStageMuted: Color(0xFFCFE8D8),
    cautionStageMuted: Color(0xFF402E00),
    stopStage: Color(0xFF8F160A),
    onStopStage: Color(0xFFFFFFFF),
    stopStageMuted: Color(0xFFFFE0DA),
  );

  Color fill(Severity s) => switch (s) {
    Severity.info => raised,
    Severity.caution || Severity.warning => caution,
    Severity.danger => danger,
  };

  Color onFill(Severity s) => switch (s) {
    Severity.info => ink,
    Severity.caution || Severity.warning => onCaution,
    Severity.danger => onDanger,
  };

  Color inkFor(Severity s) => switch (s) {
    Severity.info => inkMuted,
    Severity.caution || Severity.warning => cautionInk,
    Severity.danger => dangerInk,
  };

  GuideStage stage(GuideTone tone) => switch (tone) {
    GuideTone.neutral => GuideStage(tone, bg, ink, inkMuted),
    GuideTone.clear => GuideStage(
      tone,
      clearStage,
      onClearStage,
      clearStageMuted,
    ),
    GuideTone.caution => GuideStage(
      tone,
      caution,
      onCaution,
      cautionStageMuted,
    ),
    GuideTone.stop => GuideStage(tone, stopStage, onStopStage, stopStageMuted),
  };

  @override
  CaneColors copyWith() => this;

  @override
  CaneColors lerp(CaneColors? other, double t) =>
      t < 0.5 || other == null ? this : other;
}

enum GuideTone { neutral, clear, caution, stop }

@immutable
class GuideStage {
  const GuideStage(this.tone, this.bg, this.ink, this.muted);
  final GuideTone tone;
  final Color bg;
  final Color ink;
  final Color muted;

  bool get flooded => tone != GuideTone.neutral;

  Brightness get iconBrightness =>
      ThemeData.estimateBrightnessForColor(bg) == Brightness.dark
      ? Brightness.light
      : Brightness.dark;
}

extension CaneTheme on BuildContext {
  CaneColors get colors => Theme.of(this).extension<CaneColors>()!;
  CaneType get type => CaneType(colors);
}

class CaneType {
  const CaneType(this._c);
  final CaneColors _c;

  static const family = 'Atkinson';
  static const mono = 'AtkinsonMono';

  TextStyle _style(
    double size,
    int weight, {
    double height = 1.25,
    double spacing = 0,
    Color? color,
    String font = family,
  }) => TextStyle(
    fontFamily: font,
    fontFamilyFallback: const ['NotoSansKR'],
    fontSize: size,
    height: height,
    letterSpacing: spacing,
    fontWeight: FontWeight.values[(weight ~/ 100) - 1],
    fontVariations: [FontVariation.weight(weight.toDouble())],
    fontFeatures: const [FontFeature.tabularFigures()],
    color: color ?? _c.ink,
  );

  TextStyle get display => _style(40, 700, height: 1.08, spacing: -1.0);

  TextStyle get numeral => _style(72, 700, height: 1, spacing: -4, font: mono);

  TextStyle get reading =>
      _style(32, 700, height: 1.1, spacing: -1.5, font: mono);

  TextStyle get tag => _style(16, 700, height: 1.2, spacing: 0.4, font: mono);
  TextStyle get title => _style(30, 700, height: 1.15, spacing: -0.4);
  TextStyle get heading => _style(21, 700, height: 1.2);
  TextStyle get body => _style(18, 400, height: 1.4);
  TextStyle get bodyStrong => _style(18, 700, height: 1.3);
  TextStyle get label => _style(17, 700, height: 1.2);
  TextStyle get small => _style(16, 500, height: 1.3, color: _c.inkMuted);
  TextStyle get wordmark => _style(25, 700, height: 1.0, spacing: -0.7);
}

abstract final class Insets {
  static const page = 20.0;
  static const screenTop = 8.0;
  static const screenBottom = 20.0;
  static const afterHeader = 14.0;
  static const radius = 24.0;
  static const radiusSmall = 14.0;

  static const radiusTile = 20.0;

  static const ledge = 5.0;

  static const tap = 60.0;
}

ThemeData buildTheme(CaneColors c) {
  final type = CaneType(c);
  final scheme = ColorScheme(
    brightness: c.brightness,
    primary: c.accent,
    onPrimary: c.onAccent,
    secondary: c.accent,
    onSecondary: c.onAccent,
    error: c.danger,
    onError: c.onDanger,
    surface: c.surface,
    onSurface: c.ink,
    onSurfaceVariant: c.inkMuted,
    outline: c.control,
    outlineVariant: c.outline,
    surfaceContainerHighest: c.raised,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.bg,
    fontFamily: CaneType.family,
    fontFamilyFallback: const ['NotoSansKR'],
    extensions: [c],
    splashFactory: InkSparkle.splashFactory,
    textTheme: TextTheme(
      bodyLarge: type.body,
      bodyMedium: type.body,
      titleMedium: type.bodyStrong,
      labelLarge: type.label,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: c.bg,
      foregroundColor: c.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: type.heading,
      systemOverlayStyle: c.isDark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.bg,
      labelStyle: type.small,
      floatingLabelStyle: type.small.copyWith(color: c.accentInk),
      hintStyle: type.body.copyWith(color: c.inkMuted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Insets.radiusSmall),
        borderSide: BorderSide(color: c.control, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Insets.radiusSmall),
        borderSide: BorderSide(color: c.control, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Insets.radiusSmall),
        borderSide: BorderSide(color: c.accentInk, width: 3),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.onAccent : c.bg,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.accent : c.control,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.accent : c.control,
      ),
    ),
    dividerTheme: DividerThemeData(color: c.outline, thickness: 1, space: 1),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.ink,
      contentTextStyle: type.body.copyWith(color: c.bg),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
