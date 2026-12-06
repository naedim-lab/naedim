import 'package:flutter/material.dart';

import '../../core/guidance/engine.dart';
import '../../l10n/copy.dart';
import '../theme.dart';
import 'controls.dart';

class LookAheadButton extends StatelessWidget {
  const LookAheadButton({
    super.key,
    required this.engine,
    this.enabled = true,
    this.height = Insets.tap,
  });

  final GuidanceEngine engine;
  final bool enabled;
  final double height;

  @override
  Widget build(BuildContext context) => BigButton(
    label: context.copy.lookAheadAction,
    hint: engine.imuAlive ? null : context.copy.lookAheadManualNote,
    icon: Icons.travel_explore_rounded,
    height: height,
    onPressed: enabled
        ? () {
            if (!engine.requestLookAhead()) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(context.copy.lookAheadUnavailable)),
              );
            }
          }
        : null,
  );
}
