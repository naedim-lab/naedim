import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../l10n/copy.dart';
import '../theme.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? context.colors.ink;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ExcludeSemantics(
          child: SizedBox.square(
            dimension: 26,
            child: CustomPaint(painter: _NaedimMarkPainter(ink)),
          ),
        ),
        const SizedBox(width: 9),
        Flexible(
          child: Text(
            context.copy.appName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textHeightBehavior: const TextHeightBehavior(
              applyHeightToFirstAscent: false,
              applyHeightToLastDescent: false,
            ),
            style: context.type.wordmark.copyWith(color: ink),
          ),
        ),
      ],
    );
  }
}

class _NaedimMarkPainter extends CustomPainter {
  const _NaedimMarkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    Paint stroke(double width, [double alpha = 1.0]) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = alpha == 1.0 ? color : color.withValues(alpha: alpha);

    final cane = Path()
      ..moveTo(w * 0.14, h * 0.84)
      ..cubicTo(w * 0.22, h * 0.54, w * 0.36, h * 0.34, w * 0.55, h * 0.21);
    canvas.drawPath(cane, stroke(w * 0.138));

    final origin = Offset(w * 0.39, h * 0.56);
    canvas.drawArc(
      Rect.fromCircle(center: origin, radius: w * 0.31),
      -math.pi * 0.16,
      math.pi * 0.39,
      false,
      stroke(w * 0.098, 0.88),
    );
    canvas.drawArc(
      Rect.fromCircle(center: origin, radius: w * 0.49),
      -math.pi * 0.21,
      math.pi * 0.48,
      false,
      stroke(w * 0.088, 0.48),
    );
  }

  @override
  bool shouldRepaint(_NaedimMarkPainter old) => old.color != color;
}
