import '../../l10n/copy.dart';

import 'package:flutter/material.dart';

import '../../core/guidance/engine.dart';
import '../../core/model/events.dart';
import '../../core/model/hazard.dart';
import '../theme.dart';
import '../widgets/controls.dart';
import '../widgets/cane_status.dart';
import '../widgets/severity.dart';

enum _Filter { all, hazards, system }

class OverviewScreen extends StatefulWidget {
  const OverviewScreen({
    super.key,
    required this.engine,
    this.onBack,
    this.onOpenSettings,
  });
  final GuidanceEngine engine;
  final VoidCallback? onBack;
  final VoidCallback? onOpenSettings;

  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> {
  _Filter _filter = _Filter.all;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.engine,
      builder: (context, _) {
        final all = widget.engine.events;
        final events = [
          for (final e in all)
            if (_filter == _Filter.all ||
                (_filter == _Filter.hazards) == (e.type == EventType.hazard))
              e,
        ];
        final t = context.type;

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                widget.onBack != null ? Insets.page - 12 : Insets.page,
                Insets.screenTop,
                widget.onOpenSettings != null ? Insets.page - 12 : Insets.page,
                0,
              ),
              sliver: SliverToBoxAdapter(
                child: PageTitle(
                  context.copy.overview,
                  onBack: widget.onBack,
                  trailing: widget.onOpenSettings == null
                      ? null
                      : IconButton(
                          tooltip: context.copy.settings,
                          color: context.colors.ink,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: const Icon(Icons.tune_rounded, size: 24),
                          onPressed: widget.onOpenSettings,
                        ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: Insets.page),
              sliver: SliverList.list(
                children: [
                  CaneStatus(engine: widget.engine),
                  SectionHeading(context.copy.activity),
                  ChoiceRow<_Filter>(
                    label: context.copy.show,
                    showLabel: false,
                    value: _filter,
                    options: [
                      (_Filter.all, context.copy.all),
                      (_Filter.hazards, context.copy.alerts),
                      (_Filter.system, context.copy.cane),
                    ],
                    onChanged: (f) => setState(() => _filter = f),
                  ),
                  const SizedBox(height: 14),
                ],
              ),
            ),
            if (events.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.all(Insets.page),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.history_rounded,
                        size: 44,
                        color: context.colors.inkMuted,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        context.copy.emptyActivity,
                        textAlign: TextAlign.center,
                        style: t.body.copyWith(color: context.colors.inkMuted),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  Insets.page,
                  0,
                  Insets.page,
                  Insets.screenBottom,
                ),
                sliver: SliverList.separated(
                  itemCount: events.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (context, i) => _EventRow(
                    event: events[i],
                    time: MaterialLocalizations.of(context)
                        .formatTimeOfDay(TimeOfDay.fromDateTime(events[i].at)),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event, required this.time});
  final CaneEvent event;
  final String time;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.colors;
    final e = event;
    final icon = switch (e.type) {
      EventType.hazard => severityIcon(e.severity),
      EventType.emergency => Icons.sos_rounded,
      EventType.system =>
        e.severity >= Severity.warning
            ? Icons.warning_rounded
            : Icons.sensors_rounded,
    };
    final severityWord = switch (e.severity) {
      Severity.danger =>
        e.type == EventType.hazard ? context.copy.stop : context.copy.urgent,
      Severity.warning => context.copy.warning,
      Severity.caution => context.copy.caution,
      Severity.info => '',
    };
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: c.fill(e.severity),
                  shape: BoxShape.circle,
                  border: e.severity == Severity.info
                      ? Border.all(color: c.control)
                      : null,
                ),
                child: Icon(icon, size: 24, color: c.onFill(e.severity)),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.titleFor(context.language), style: t.bodyStrong),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (severityWord.isNotEmpty) severityWord,
                      ?e.detailFor(context.language),
                      time,
                    ].join(' · '),
                    style: t.small,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
