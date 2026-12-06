import '../../l10n/copy.dart';

import 'package:flutter/material.dart';

import '../../core/guidance/phrases.dart';
import '../../core/model/hazard.dart';
import '../theme.dart';

IconData severityIcon(Severity s) => switch (s) {
  Severity.info => Icons.circle_outlined,
  Severity.caution => Icons.warning_amber_rounded,
  Severity.warning => Icons.warning_rounded,
  Severity.danger => Icons.dangerous_rounded,
};

class SeverityBadge extends StatelessWidget {
  const SeverityBadge(this.severity, {super.key, this.label});
  final Severity severity;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = c.onFill(severity);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.fill(severity),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 14, 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(severityIcon(severity), size: 22, color: fg),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label ?? Phrases.severity(severity, context.language),
                style: context.type.label.copyWith(color: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
