import '../../l10n/copy.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

enum ButtonTone { primary, neutral, danger, dangerOutline }

class BigButton extends StatefulWidget {
  const BigButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.tone = ButtonTone.neutral,
    this.height = Insets.tap,
    this.hint,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final ButtonTone tone;
  final double height;

  final String? hint;
  final bool expand;

  @override
  State<BigButton> createState() => _BigButtonState();
}

class _BigButtonState extends State<BigButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final height = widget.height;
    final onPressed = widget.onPressed;
    final (face, edge, fg) = switch (widget.tone) {
      ButtonTone.primary => (c.accent, c.accentEdge, c.onAccent),
      ButtonTone.neutral => (c.raised, c.raisedEdge, c.accentInk),
      ButtonTone.danger => (c.danger, c.dangerEdge, c.onDanger),
      ButtonTone.dangerOutline => (c.dangerSoft, c.dangerSoftEdge, c.dangerInk),
    };
    final enabled = onPressed != null;
    final radius = BorderRadius.circular(height > 90 ? 28 : Insets.radiusTile);
    final still = MediaQuery.disableAnimationsOf(context);
    final sink = _down && enabled ? Insets.ledge - 1 : 0.0;
    final duration = still ? Duration.zero : const Duration(milliseconds: 70);

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      hint: widget.hint,
      excludeSemantics: true,
      onTap: onPressed,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: AnimatedPadding(
          duration: duration,
          padding: EdgeInsets.only(top: sink),
          child: DecoratedBox(
            decoration: BoxDecoration(color: edge, borderRadius: radius),
            child: AnimatedPadding(
              duration: duration,
              padding: EdgeInsets.only(bottom: Insets.ledge - sink),
              child: Material(
                color: face,
                borderRadius: radius,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  splashFactory: NoSplash.splashFactory,
                  highlightColor: edge.withValues(alpha: 0.18),
                  onHighlightChanged: (v) => setState(() => _down = v),
                  onTap: onPressed == null
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          onPressed();
                        },
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: height - Insets.ledge,
                      minWidth: widget.expand ? double.infinity : 48,
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: height <= 56 ? 12 : 14,
                        vertical: 10,
                      ),
                      child: Row(
                        mainAxisSize: widget.expand
                            ? MainAxisSize.max
                            : MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (widget.icon != null) ...[
                            Icon(
                              widget.icon,
                              color: fg,
                              size: height <= 56 ? 20 : 26,
                            ),
                            SizedBox(width: height <= 56 ? 8 : 10),
                          ],
                          Flexible(
                            child: Text(
                              widget.label,
                              textAlign: TextAlign.center,
                              style: context.type.label.copyWith(
                                color: fg,
                                fontSize: height >= 100
                                    ? 28
                                    : height >= 68
                                    ? 20
                                    : 17,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum StageButtonTone { quiet, primary, sos }

class StageButton extends StatelessWidget {
  const StageButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    required this.ink,
    required this.canvas,
    this.tone = StageButtonTone.quiet,
    this.hint,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final Color ink;
  final Color canvas;
  final StageButtonTone tone;
  final String? hint;

  static (Color face, Color glyph, Color rim) palette({
    required StageButtonTone tone,
    required Color ink,
    required Color canvas,
    required CaneColors colors,
  }) {
    final sosFace = canvas == colors.stopStage
        ? Color.lerp(colors.stopStage, Colors.black, 0.45)!
        : colors.stopStage;
    return switch (tone) {
      StageButtonTone.quiet => (Colors.transparent, ink, ink),
      StageButtonTone.primary => (ink, canvas, ink),
      StageButtonTone.sos => (sosFace, colors.onStopStage, ink),
    };
  }

  @override
  Widget build(BuildContext context) {
    final (face, glyph, rim) = palette(
      tone: tone,
      ink: ink,
      canvas: canvas,
      colors: context.colors,
    );
    final large = MediaQuery.textScalerOf(context).scale(16) > 22;
    final style = context.type.label.copyWith(
      fontSize: large ? 16 : 17,
      height: 1.15,
      color: glyph,
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Insets.radiusTile),
    );
    final minHeight = large
        ? 48.0
        : tone == StageButtonTone.primary
        ? 58.0
        : 54.0;

    return Semantics(
      button: true,
      label: label,
      hint: hint,
      excludeSemantics: true,
      onTap: onPressed,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: shape,
          highlightColor: ink.withValues(alpha: 0.12),
          onTap: () {
            HapticFeedback.selectionClick();
            onPressed();
          },
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: face,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Insets.radiusTile),
                side: BorderSide(color: rim, width: 2),
              ),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHeight),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: large ? 10 : 14,
                  vertical: large ? 6 : 10,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: large ? 22 : 24, color: glyph),
                    SizedBox(width: large ? 8 : 10),
                    Flexible(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: style,
                      ),
                    ),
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

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 12),
    child: Semantics(
      header: true,
      child: Text(text, style: context.type.heading),
    ),
  );
}

class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key, this.onBack, this.trailing});
  final String text;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => PageHeader(
    leading: onBack == null
        ? null
        : IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            color: context.colors.ink,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: onBack,
          ),
    trailing: trailing,
    child: Semantics(
      header: true,
      child: Text(
        text,
        textHeightBehavior: const TextHeightBehavior(
          applyHeightToFirstAscent: false,
          applyHeightToLastDescent: false,
        ),
        style: context.type.title,
      ),
    ),
  );
}

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.child,
    this.leading,
    this.trailing,
  });
  final Widget child;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 4),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 4)],
          Expanded(child: child),
          if (trailing != null) ...[const SizedBox(width: 4), trailing!],
        ],
      ),
    ),
  );
}

class ChoiceRow<T> extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.showLabel = true,
  });

  final String label;
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      label: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showLabel) ...[
            ExcludeSemantics(
              child: Text(label, style: context.type.bodyStrong),
            ),
            const SizedBox(height: 10),
          ],
          DecoratedBox(
            decoration: BoxDecoration(
              color: c.raised,
              borderRadius: BorderRadius.circular(Insets.radiusTile),
            ),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Row(
                children: [
                  for (final (option, text) in options)
                    Expanded(
                      child: _Choice(
                        text: text,
                        selected: option == value,
                        onTap: () => onChanged(option),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.text,
    required this.selected,
    required this.onTap,
  });
  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      label: text,
      excludeSemantics: true,
      onTap: onTap,
      child: DecoratedBox(
        decoration: selected
            ? BoxDecoration(
                color: c.accent,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(color: c.accentEdge, offset: const Offset(0, 3)),
                ],
              )
            : const BoxDecoration(),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 8,
                  ),
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    style: context.type.label.copyWith(
                      color: selected ? c.onAccent : c.inkMuted,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class StepperRow extends StatelessWidget {
  const StepperRow({
    super.key,
    required this.label,
    required this.valueText,
    required this.onDecrease,
    required this.onIncrease,
    this.note,
  });

  final String label;
  final String valueText;

  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    return Semantics(
      container: true,
      label: label,
      value: valueText,
      hint: note,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(child: Text(label, style: t.bodyStrong)),
          if (note != null)
            ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(note!, style: t.small),
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              _StepButton(
                icon: Icons.remove_rounded,
                label: context.copy.decrease(label),
                onTap: onDecrease,
              ),
              Expanded(
                child: ExcludeSemantics(
                  child: Text(
                    valueText,
                    textAlign: TextAlign.center,
                    style: t.reading,
                  ),
                ),
              ),
              _StepButton(
                icon: Icons.add_rounded,
                label: context.copy.increase(label),
                onTap: onIncrease,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.label, this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.4 : 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border(
              top: BorderSide(color: c.control, width: 1.5),
              left: BorderSide(color: c.control, width: 1.5),
              right: BorderSide(color: c.control, width: 1.5),
              bottom: BorderSide(color: c.control, width: 4),
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap == null
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      onTap!();
                    },
              child: SizedBox(
                width: Insets.tap,
                height: Insets.tap,
                child: Icon(icon, size: 30, color: c.accentInk),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.note,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    return MergeSemantics(
      child: InkWell(
        borderRadius: BorderRadius.circular(Insets.radiusSmall),
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged(!value);
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Insets.tap),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: t.bodyStrong),
                      if (note != null) ...[
                        const SizedBox(height: 2),
                        Text(note!, style: t.small),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Switch(value: value, onChanged: onChanged),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
