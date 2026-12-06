import '../../l10n/copy.dart';

import 'package:flutter/material.dart';

import '../../core/guidance/engine.dart';
import '../../core/model/events.dart';
import '../theme.dart';
import '../widgets/controls.dart';

class EmergencyScreen extends StatelessWidget {
  const EmergencyScreen({super.key, required this.engine});
  final GuidanceEngine engine;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.type;
    final state = engine.emergency;
    final name = engine.settings.emergencyContactName.trim();
    final hasContact = engine.settings.hasEmergencyContact;
    final who = name.isEmpty ? context.copy.emergencyContact : name;

    final List<Widget> body;
    switch (state) {
      case EmergencyCountdown(:final reason, :final remainingS, :final totalS):
        body = [
          Semantics(
            header: true,
            child: Text(
              reason == EmergencyReason.possibleFall
                  ? context.copy.caneDroppedQuestion
                  : context.copy.callingHelp,
              style: t.display,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            hasContact
                ? context.copy.contactingIn(who)
                : context.copy.noContactCountdown,
            style: t.body.copyWith(color: c.inkMuted),
          ),
          const SizedBox(height: 12),
          Semantics(
            label: context.copy.secondsSpoken(remainingS),
            excludeSemantics: true,
            child: Text(
              '$remainingS',
              style: t.numeral.copyWith(fontSize: 120),
            ),
          ),
          const SizedBox(height: 16),
          ExcludeSemantics(
            child: Container(
              height: 10,
              decoration: BoxDecoration(
                color: c.raised,
                borderRadius: BorderRadius.circular(5),
              ),
              clipBehavior: Clip.antiAlias,
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: (remainingS / totalS).clamp(0.0, 1.0),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.danger,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          const Spacer(),
          const SizedBox(height: 24),
          BigButton(
            label: context.copy.imOkay,
            hint: context.copy.cancelHelpHint,
            icon: Icons.check_rounded,
            tone: ButtonTone.primary,
            height: 132,
            onPressed: engine.cancelEmergency,
          ),
        ];
      case EmergencyActive(:final contacted):
        body = [
          Semantics(
            header: true,
            child: Text(context.copy.helpRequested, style: t.display),
          ),
          const SizedBox(height: 12),
          Text(
            !hasContact
                ? context.copy.noContactActive
                : switch (contacted) {
                    null => context.copy.reachingContact(who),
                    true => context.copy.messageReady(who),
                    false => context.copy.couldNotReach(who),
                  },
            style: t.body.copyWith(color: c.inkMuted),
          ),
          const Spacer(),
          const SizedBox(height: 24),
          BigButton(
            label: context.copy.endEmergency,
            icon: Icons.close_rounded,
            tone: ButtonTone.neutral,
            height: 96,
            onPressed: () =>
                engine.cancelEmergency(spoken: context.copy.emergencyEnded),
          ),
        ];
      case NoEmergency():
        body = const [];
    }

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(color: context.colors.bg),
        child: SafeArea(
          child: Semantics(
            scopesRoute: true,
            explicitChildNodes: true,
            label: context.copy.emergency,
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  Insets.page,
                  28,
                  Insets.page,
                  20,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (box.maxHeight - 48).clamp(0.0, double.infinity),
                  ),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: body,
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
