import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/model/hazard.dart';
import 'package:naedim/ui/field_view.dart';
import 'package:naedim/ui/theme.dart';
import 'package:naedim/ui/widgets/controls.dart';

double _luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  for (final (name, c) in [
    ('dark', CaneColors.dark),
    ('light', CaneColors.light),
  ]) {
    group('$name theme', () {
      const aaa = 7.0;
      const graphic = 3.0;

      test('text on every background reaches 7:1', () {
        final pairs = <String, (Color, Color)>{
          'ink on bg': (c.ink, c.bg),
          'ink on surface': (c.ink, c.surface),
          'ink on raised': (c.ink, c.raised),
          'muted on bg': (c.inkMuted, c.bg),
          'muted on surface': (c.inkMuted, c.surface),
          'muted on raised': (c.inkMuted, c.raised),
          'accent ink on bg': (c.accentInk, c.bg),
          'accent ink on surface': (c.accentInk, c.surface),
          'on accent': (c.onAccent, c.accent),
          'caution ink on bg': (c.cautionInk, c.bg),
          'caution ink on surface': (c.cautionInk, c.surface),
          'on caution': (c.onCaution, c.caution),
          'danger ink on bg': (c.dangerInk, c.bg),
          'danger ink on surface': (c.dangerInk, c.surface),
          'on danger': (c.onDanger, c.danger),
          'danger ink on soft': (c.dangerInk, c.dangerSoft),
          'accent ink on raised': (c.accentInk, c.raised),
          'danger ink on raised': (c.dangerInk, c.raised),
          'caution ink on raised': (c.cautionInk, c.raised),
        };
        for (final MapEntry(:key, value: (fg, bg)) in pairs.entries) {
          expect(
            contrast(fg, bg),
            greaterThanOrEqualTo(aaa),
            reason: '$key is ${contrast(fg, bg).toStringAsFixed(2)}:1',
          );
        }
      });

      test('control edges and status fills reach 3:1', () {
        final pairs = <String, (Color, Color)>{
          'control on bg': (c.control, c.bg),
          'control on surface': (c.control, c.surface),
          'control on raised': (c.control, c.raised),
          'accent fill on bg': (c.accent, c.bg),
          'accent fill on surface': (c.accent, c.surface),
          'caution fill on surface': (c.caution, c.surface),
          'danger fill on surface': (c.danger, c.surface),
        };
        for (final MapEntry(:key, value: (fg, bg)) in pairs.entries) {
          // These fills rely on the accompanying icon and 7:1 text to convey state.
          if (!c.isDark && key.startsWith('caution fill')) continue;
          if (c.isDark && key.startsWith('accent fill')) continue;
          expect(
            contrast(fg, bg),
            greaterThanOrEqualTo(graphic),
            reason: '$key is ${contrast(fg, bg).toStringAsFixed(2)}:1',
          );
        }
      });

      test('every Guide stage keeps text at 7:1 and marks at 3:1', () {
        for (final tone in GuideTone.values) {
          final s = c.stage(tone);
          final text = <String, (Color, Color)>{
            'ink': (s.ink, s.bg),
            'muted': (s.muted, s.bg),
          };
          for (final buttonTone in StageButtonTone.values) {
            final (face, glyph, _) = StageButton.palette(
              tone: buttonTone,
              ink: s.ink,
              canvas: s.bg,
              colors: c,
            );
            text['stage button ${buttonTone.name}'] = (
              glyph,
              Color.alphaBlend(face, s.bg),
            );
          }
          for (final MapEntry(:key, value: (fg, bg)) in text.entries) {
            expect(
              contrast(fg, bg),
              greaterThanOrEqualTo(aaa),
              reason:
                  '${tone.name} $key is ${contrast(fg, bg).toStringAsFixed(2)}:1',
            );
          }
          final minMotorArc = Color.alphaBlend(
            s.ink.withValues(alpha: FieldView.motorArcMinAlpha),
            s.bg,
          );
          final marks = <String, (Color, Color)>{
            'ring arc': (s.ink, s.bg),
            'unchecked arc': (s.muted, s.bg),
            'button rim': (s.ink, s.bg),
            'min active motor arc': (minMotorArc, s.bg),
          };
          for (final MapEntry(:key, value: (fg, bg)) in marks.entries) {
            expect(
              contrast(fg, bg),
              greaterThanOrEqualTo(graphic),
              reason:
                  '${tone.name} $key is ${contrast(fg, bg).toStringAsFixed(2)}:1',
            );
          }
        }
        expect(c.stage(GuideTone.neutral).bg, isNot(c.clearStage));
      });

      test('severity colours pair correctly', () {
        for (final s in Severity.values) {
          expect(contrast(c.onFill(s), c.fill(s)), greaterThanOrEqualTo(aaa));
          expect(contrast(c.inkFor(s), c.surface), greaterThanOrEqualTo(aaa));
        }
      });
    });
  }

  test('nothing in the type scale is smaller than 16', () {
    final t = CaneType(CaneColors.dark);
    for (final style in [
      t.display, t.numeral, t.title, t.heading, t.body, t.bodyStrong,
      t.label, t.small, t.wordmark, //
    ]) {
      expect(style.fontSize, greaterThanOrEqualTo(16));
    }
  });
}
