import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/copy.dart';

import '../core/guidance/phrases.dart';
import '../core/model/hazard.dart';
import '../core/model/settings.dart';
import '../core/protocol/haptic_command.dart';
import 'theme.dart';
import 'widgets/severity.dart';

class FieldView extends StatefulWidget {
  const FieldView({
    super.key,
    required this.hazards,
    required this.haptics,
    required this.settings,
    required this.active,
    required this.checkedZones,
    this.padActive = true,
    this.centerIcon,
    this.centerLabel,
    this.foreground,
    this.mutedForeground,
    this.size = 220,
  });

  final List<Hazard> hazards;
  final HapticCommand haptics;
  final CaneSettings settings;

  final bool active;

  final Set<Zone> checkedZones;

  final bool padActive;

  final IconData? centerIcon;

  final String? centerLabel;

  final Color? foreground;

  final Color? mutedForeground;

  final double size;

  static const motorArcMinAlpha = 0.65;

  @override
  State<FieldView> createState() => _FieldViewState();
}

class _FieldViewState extends State<FieldView>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(FieldView old) {
    super.didUpdateWidget(old);
    _sync();
  }

  // Keep the pulse timings in sync with cane::patternOn in CaneController.h.
  bool get _hasPulsingPattern => switch (widget.haptics.pattern) {
    HapticPattern.slowPulse ||
    HapticPattern.fastPulse ||
    HapticPattern.sos => true,
    _ => false,
  };

  void _sync() {
    final animate =
        widget.active &&
        widget.padActive &&
        !widget.haptics.isSilent &&
        _hasPulsingPattern &&
        !MediaQuery.disableAnimationsOf(context);
    if (animate && !_pulse.isAnimating) {
      _pulse.repeat();
    } else if (!animate && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Hazard? _top(Zone zone) => widget.hazards
      .where((h) => h.zone == zone && h.severity >= Severity.caution)
      .firstOrNull;

  String _describe() {
    if (!widget.active) return context.copy.fieldInactive;
    final copy = context.copy;
    final parts = <String>[];
    for (final zone in [Zone.left, Zone.center, Zone.right]) {
      final h = _top(zone);
      final name = Phrases.zoneShort(zone, widget.settings.language);
      parts.add(
        h == null
            ? widget.checkedZones.contains(zone)
                  ? copy.fieldClear(name)
                  : copy.fieldUnknown(name)
            : copy.fieldHazard(
                name,
                Phrases.label(h.label, h.kind, widget.settings.language),
                '${h.distanceIsEstimate ? copy.aboutPrefix : ''}'
                '${Phrases.distance(h.distanceM, widget.settings.unit, widget.settings.language)}',
              ),
      );
    }
    if (widget.padActive && widget.haptics.pattern == HapticPattern.alarm) {
      parts.add(copy.fieldAllStop);
    }
    return copy.fieldDescription(parts.join(' '));
  }

  double _blink() {
    if (!_pulse.isAnimating) return 1;
    final ageMs = (_pulse.value * 3000).floor();
    return switch (widget.haptics.pattern) {
      HapticPattern.slowPulse => ageMs % 600 < 250 ? 1.0 : 0.25,
      HapticPattern.fastPulse => ageMs % 250 < 150 ? 1.0 : 0.25,
      HapticPattern.sos => 0.5 + 0.5 * math.cos(_pulse.value * 6 * math.pi),
      _ => 1,
    };
  }

  _Arc _arc(Zone zone, Hazard? primary) {
    final motor = widget.active && widget.padActive
        ? widget.haptics.intensity(zone)
        : 0;
    final alarm =
        widget.active &&
        widget.padActive &&
        widget.haptics.pattern == HapticPattern.alarm;
    final level = alarm ? 255 : motor;
    if (!widget.active) return const _Arc(_Kind.inactive);
    final top = _top(zone);
    if (top != null) {
      return _Arc(_Kind.hazard, level, identical(top, primary));
    }
    return _Arc(
      widget.checkedZones.contains(zone) ? _Kind.clear : _Kind.unchecked,
      level,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = widget.foreground ?? c.ink;
    final muted = widget.mutedForeground ?? c.inkMuted;
    final primary = widget.active
        ? widget.hazards
              .where((h) => h.severity >= Severity.caution)
              .firstOrNull
        : null;
    final icon =
        widget.centerIcon ??
        (primary == null ? null : severityIcon(primary.severity));
    final size = widget.size;
    return Semantics(
      image: true,
      label: _describe(),
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: size,
          child: AnimatedBuilder(
            animation: _pulse,
            builder: (context, child) => CustomPaint(
              painter: _RingPainter(
                arcs: [
                  for (final zone in [Zone.left, Zone.center, Zone.right])
                    _arc(zone, primary),
                ],
                fg: fg,
                muted: muted,
                blink: _blink(),
              ),
              child: child,
            ),
            child: icon == null
                ? null
                : Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: size * 0.16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            icon,
                            size: widget.centerLabel == null
                                ? size * 0.38
                                : size * 0.28,
                            color: fg,
                          ),
                          if (widget.centerLabel case final label?) ...[
                            SizedBox(height: size * 0.025),
                            Text(
                              label,
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              style: context.type.heading.copyWith(
                                fontSize: (size * 0.095).clamp(16.0, 26.0),
                                height: 1.1,
                                color: fg,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

enum _Kind { inactive, unchecked, clear, hazard }

class _Arc {
  const _Arc(this.kind, [this.motorLevel = 0, this.primary = false]);

  final _Kind kind;
  final int motorLevel;
  final bool primary;

  @override
  bool operator ==(Object other) =>
      other is _Arc &&
      other.kind == kind &&
      other.motorLevel == motorLevel &&
      other.primary == primary;

  @override
  int get hashCode => Object.hash(kind, motorLevel, primary);
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.arcs,
    required this.fg,
    required this.muted,
    required this.blink,
  });

  final List<_Arc> arcs;
  final Color fg;
  final Color muted;
  final double blink;

  static const _centres = [198.0, 270.0, 342.0];
  static const _span = 60.0;
  static const _gap = 12.0;

  static double _rad(double deg) => deg * math.pi / 180;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final scale = (size.shortestSide / 240).clamp(0.75, 1.35);
    final r = size.shortestSide / 2 - 19 * scale;
    final rect = Rect.fromCircle(center: centre, radius: r);
    Paint stroke(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = color;

    final baseStart = _centres.last + _span / 2 + _gap;
    final baseEnd = _centres.first - _span / 2 - _gap + 360;
    canvas.drawArc(
      rect,
      _rad(baseStart),
      _rad(baseEnd - baseStart),
      false,
      stroke(muted.withValues(alpha: 0.35), 2.5 * scale),
    );

    for (final (i, arc) in arcs.indexed) {
      final from = _centres[i] - _span / 2;
      switch (arc.kind) {
        case _Kind.inactive:
          _dashed(canvas, rect, from, _span, stroke(muted, 3.5 * scale));
        case _Kind.unchecked:
          _dashed(canvas, rect, from, _span, stroke(muted, 5.5 * scale));
        case _Kind.clear:
          canvas.drawArc(
            rect,
            _rad(from),
            _rad(_span),
            false,
            stroke(fg, 7 * scale),
          );
        case _Kind.hazard:
          canvas.drawArc(
            rect,
            _rad(from),
            _rad(_span),
            false,
            stroke(fg, 13 * scale),
          );
      }
      if (arc.motorLevel > 0) {
        final level = (arc.motorLevel / 255).clamp(0.0, 1.0);
        final alpha =
            FieldView.motorArcMinAlpha +
            (1 - FieldView.motorArcMinAlpha) * blink * (0.4 + 0.6 * level);
        canvas.drawArc(
          Rect.fromCircle(center: centre, radius: r + 16 * scale),
          _rad(from + 6),
          _rad(_span - 12),
          false,
          stroke(fg.withValues(alpha: alpha), 4.5 * scale),
        );
      }
    }

    for (final (i, arc) in arcs.indexed) {
      if (arc.kind != _Kind.hazard) continue;
      final at =
          centre +
          Offset(math.cos(_rad(_centres[i])), math.sin(_rad(_centres[i]))) * r;
      final radius = (arc.primary ? 14.5 : 12.0) * scale;
      canvas.drawCircle(
        at,
        radius + 7.5 * scale,
        Paint()..color = fg.withValues(alpha: 0.28),
      );
      canvas.drawCircle(at, radius, Paint()..color = fg);
    }
  }

  void _dashed(Canvas canvas, Rect rect, double from, double span, Paint p) {
    final r = rect.width / 2;
    final arcLen = r * _rad(span);
    final count = math.max(3, (arcLen / 22).round());
    const gapRatio = 0.72;
    final dash = span / (count + (count - 1) * gapRatio);
    final step = dash * (1 + gapRatio);
    p.strokeCap = StrokeCap.butt;
    for (var i = 0; i < count; i++) {
      canvas.drawArc(rect, _rad(from + i * step), _rad(dash), false, p);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fg != fg ||
      old.muted != muted ||
      old.blink != blink ||
      !_sameArcs(old.arcs, arcs);

  static bool _sameArcs(List<_Arc> a, List<_Arc> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
