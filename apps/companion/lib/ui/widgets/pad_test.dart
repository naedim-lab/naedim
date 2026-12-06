import '../../l10n/copy.dart';

import 'package:flutter/material.dart';

import '../../core/guidance/engine.dart';
import '../../core/model/hazard.dart';
import 'controls.dart';

class PadTest extends StatelessWidget {
  const PadTest({super.key, required this.engine, this.buttonHeight = 76});
  final GuidanceEngine engine;
  final double buttonHeight;

  Future<void> _tap(BuildContext context, Set<Zone> zones) async {
    final copy = context.copy;
    final messenger = ScaffoldMessenger.of(context);
    final sent = await engine.testPad(zones);
    if (!sent) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(copy.padNoAnswer)));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          for (final (zone, label) in [
            (Zone.left, context.copy.left),
            (Zone.center, context.copy.middle),
            (Zone.right, context.copy.right),
          ]) ...[
            if (zone != Zone.left) const SizedBox(width: 10),
            Expanded(
              child: BigButton(
                label: label,
                hint: context.copy.tapMotor(label),
                height: buttonHeight,
                onPressed: () => _tap(context, {zone}),
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: 10),
      BigButton(
        label: context.copy.all,
        hint: context.copy.allPadHint,
        height: buttonHeight,
        onPressed: () => _tap(context, Zone.values.toSet()),
      ),
    ],
  );
}
