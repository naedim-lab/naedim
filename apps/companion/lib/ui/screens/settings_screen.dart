import '../../l10n/copy.dart';
import '../../l10n/diagnostics.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'cane_tools_screen.dart';

import '../../app/controller.dart';
import '../../core/guidance/phrases.dart';
import '../../core/model/pairing.dart';
import '../../core/model/settings.dart';
import '../theme.dart';
import '../widgets/controls.dart';

VoidCallback? _step(
  double value,
  int direction,
  ({double min, double max, double step}) range,
  void Function(double) set,
) {
  final next =
      ((value + direction * range.step) / range.step).round() * range.step;
  if (next < range.min - 1e-9 || next > range.max + 1e-9) return null;
  return () => set(double.parse(next.toStringAsFixed(2)));
}

const _rates = [0.35, 0.45, 0.55, 0.65, 0.8];

int _rateIndex(double rate) {
  var best = 0;
  for (var i = 1; i < _rates.length; i++) {
    if ((_rates[i] - rate).abs() < (_rates[best] - rate).abs()) best = i;
  }
  return best;
}

List<String> _rateNames(BuildContext context) => [
  context.copy.slow,
  context.copy.relaxed,
  context.copy.normal,
  context.copy.brisk,
  context.copy.fast,
];

String _verbosityName(BuildContext context, Verbosity v) => switch (v) {
  Verbosity.minimal => context.copy.brief,
  Verbosity.standard => context.copy.standard,
  Verbosity.detailed => context.copy.full,
};

String _strengthName(BuildContext context, HapticStrength v) => switch (v) {
  HapticStrength.low => context.copy.gentle,
  HapticStrength.medium => context.copy.medium,
  HapticStrength.high => context.copy.strong,
};

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller, this.onBack});
  final AppController controller;
  final VoidCallback? onBack;

  void _open(
    BuildContext context,
    String title,
    List<Widget> Function(BuildContext context) children,
  ) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SettingsPage(
        title: title,
        controller: controller,
        children: children,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final s = controller.settings;
        final update = controller.update;
        final copy = context.copy;
        final t = context.type;
        final named = CaneSettings.mutableKinds
            .where((k) => !s.mutedKinds.contains(k))
            .length;
        final ssid = controller.pairing.cameraSsid;

        return ListView(
          padding: const EdgeInsets.only(
            top: Insets.screenTop,
            bottom: Insets.screenBottom,
          ),
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                onBack != null ? Insets.page - 12 : Insets.page,
                0,
                Insets.page,
                0,
              ),
              child: PageTitle(copy.settings, onBack: onBack),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Insets.page),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: Insets.afterHeader),
                  _LanguageRow(
                    value: s.language,
                    onChanged: (language) =>
                        update((s) => s.copyWith(language: language)),
                  ),
                  const SizedBox(height: 6),
                  Text(copy.languageNote, style: t.small),
                  const SizedBox(height: 18),
                  const Divider(),

                  _Group(copy.settingsGroupGuidance),
                  _Rows([
                    _NavRow(
                      icon: Icons.vibration_rounded,
                      title: copy.alerts,
                      summary:
                          '${Phrases.distanceCompact(s.alertRangeM, s.unit)} · '
                          '${_strengthName(context, s.hapticStrength)}',
                      onTap: () => _open(context, copy.alerts, _alerts),
                    ),
                    _NavRow(
                      icon: Icons.record_voice_over_rounded,
                      title: copy.voice,
                      summary: s.speechEnabled
                          ? '${_verbosityName(context, s.verbosity)} · '
                                '${_rateNames(context)[_rateIndex(s.speechRate)]}'
                          : copy.voiceOff,
                      onTap: () => _open(context, copy.voice, _voice),
                    ),
                    _NavRow(
                      icon: Icons.label_outline_rounded,
                      title: copy.nameObjectsShort,
                      summary: copy.namedCount(
                        named,
                        CaneSettings.mutableKinds.length,
                      ),
                      onTap: () =>
                          _open(context, copy.nameObjectsShort, _named),
                    ),
                  ]),

                  _Group(copy.settingsGroupSafety),
                  _Rows([
                    _NavRow(
                      icon: Icons.emergency_outlined,
                      title: copy.emergency,
                      summary: _emergencySummary(context, s),
                      onTap: () => _open(context, copy.emergency, _emergency),
                    ),
                    _NavRow(
                      icon: Icons.settings_input_antenna_rounded,
                      title: copy.caneSetup,
                      summary: controller.sim != null
                          ? copy.demoCane
                          : ssid.isEmpty
                          ? copy.notSet
                          : ssid,
                      onTap: () => _open(context, copy.caneSetup, _cane),
                    ),
                  ]),

                  _Group(copy.appearance),
                  ChoiceRow<ThemeChoice>(
                    label: copy.theme,
                    showLabel: false,
                    value: s.theme,
                    options: [
                      (ThemeChoice.system, copy.auto),
                      (ThemeChoice.dark, copy.dark),
                      (ThemeChoice.light, copy.light),
                    ],
                    onChanged: (v) => update((s) => s.copyWith(theme: v)),
                  ),
                  const SizedBox(height: 20),
                  const Divider(),
                  _NavRow(
                    icon: Icons.science_outlined,
                    title: copy.testsDemo,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CaneToolsScreen(controller: controller),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  static String _emergencySummary(BuildContext context, CaneSettings s) {
    final copy = context.copy;
    final contact = !s.hasEmergencyContact
        ? copy.notSet
        : s.emergencyContactName.trim().isNotEmpty
        ? s.emergencyContactName.trim()
        : s.emergencyContactPhone.trim();
    if (!s.fallDetection) return contact;
    return '$contact · ${copy.fallCountdown(copy.seconds(s.emergencyCountdownS))}';
  }

  List<Widget> _alerts(BuildContext context) {
    final s = controller.settings;
    final update = controller.update;
    final copy = context.copy;
    final t = context.type;
    return [
      StepperRow(
        label: copy.alertRange,
        valueText: Phrases.distanceCompact(s.alertRangeM, s.unit),
        onDecrease: s.alertRangeM <= 1.0
            ? null
            : () => update((s) => s.copyWith(alertRangeM: s.alertRangeM - 0.5)),
        onIncrease: s.alertRangeM >= 4.0
            ? null
            : () => update((s) => s.copyWith(alertRangeM: s.alertRangeM + 0.5)),
      ),
      const SizedBox(height: 22),
      ChoiceRow<DistanceUnit>(
        label: copy.distanceUnit,
        value: s.unit,
        options: [
          (DistanceUnit.meters, copy.meters),
          (DistanceUnit.feet, copy.feet),
        ],
        onChanged: (v) => update((s) => s.copyWith(unit: v)),
      ),
      const Divider(height: 44),
      StepperRow(
        label: copy.padRangeCamera,
        valueText: Phrases.distanceCompact(s.cameraRingM, s.unit),
        onDecrease: _step(
          s.cameraRingM,
          -1,
          CaneSettings.cameraRingRange,
          (v) => update((s) => s.copyWith(cameraRingM: v)),
        ),
        onIncrease: _step(
          s.cameraRingM,
          1,
          CaneSettings.cameraRingRange,
          (v) => update((s) => s.copyWith(cameraRingM: v)),
        ),
      ),
      const SizedBox(height: 22),
      StepperRow(
        label: copy.padRangeTof,
        valueText: Phrases.distanceCompact(s.tofRingM, s.unit),
        onDecrease: _step(
          s.tofRingM,
          -1,
          CaneSettings.tofRingRange,
          (v) => update((s) => s.copyWith(tofRingM: v)),
        ),
        onIncrease: _step(
          s.tofRingM,
          1,
          CaneSettings.tofRingRange,
          (v) => update((s) => s.copyWith(tofRingM: v)),
        ),
      ),
      const SizedBox(height: 10),
      Text(copy.padRangeNote, style: t.small),
      const Divider(height: 44),
      ChoiceRow<HapticStrength>(
        label: copy.padStrength,
        value: s.hapticStrength,
        options: [
          for (final v in HapticStrength.values) (v, _strengthName(context, v)),
        ],
        onChanged: (v) => update((s) => s.copyWith(hapticStrength: v)),
      ),
      const SizedBox(height: 8),
      Text(copy.stopStrength, style: t.small),
      const SizedBox(height: 12),
      SwitchRow(
        label: copy.phoneBackup,
        value: s.phoneVibration,
        onChanged: (v) => update((s) => s.copyWith(phoneVibration: v)),
      ),
    ];
  }

  List<Widget> _voice(BuildContext context) {
    final s = controller.settings;
    final update = controller.update;
    final copy = context.copy;
    final t = context.type;
    final rateNames = _rateNames(context);
    final rateIndex = _rateIndex(s.speechRate);
    return [
      SwitchRow(
        label: copy.spokenAlerts,
        value: s.speechEnabled,
        onChanged: (v) => update((s) => s.copyWith(speechEnabled: v)),
      ),
      const SizedBox(height: 14),
      ChoiceRow<Verbosity>(
        label: copy.verbosity,
        value: s.verbosity,
        options: [
          for (final v in Verbosity.values) (v, _verbosityName(context, v)),
        ],
        onChanged: (v) => update((s) => s.copyWith(verbosity: v)),
      ),
      const SizedBox(height: 8),
      Text(switch (s.verbosity) {
        Verbosity.minimal => copy.briefNote,
        Verbosity.standard => copy.standardNote,
        Verbosity.detailed => copy.fullNote,
      }, style: t.small),
      const SizedBox(height: 12),
      SwitchRow(
        label: copy.lookAheadSetting,
        note: copy.lookAheadNote,
        value: s.lookAhead,
        onChanged: (v) => update((s) => s.copyWith(lookAhead: v)),
      ),
      const Divider(height: 44),
      StepperRow(
        label: copy.speakingSpeed,
        valueText: rateNames[rateIndex],
        onDecrease: rateIndex == 0
            ? null
            : () =>
                  update((s) => s.copyWith(speechRate: _rates[rateIndex - 1])),
        onIncrease: rateIndex == _rates.length - 1
            ? null
            : () =>
                  update((s) => s.copyWith(speechRate: _rates[rateIndex + 1])),
      ),
      const SizedBox(height: 16),
      BigButton(
        label: copy.hearSample,
        icon: Icons.volume_up_rounded,
        onPressed: () =>
            controller.services.speech.speak(copy.sampleAlert, interrupt: true),
      ),
    ];
  }

  List<Widget> _named(BuildContext context) {
    final s = controller.settings;
    final update = controller.update;
    return [
      Text(context.copy.nameObjectsNote, style: context.type.small),
      const SizedBox(height: 16),
      for (final (i, kind) in CaneSettings.mutableKinds.indexed) ...[
        if (i > 0) const Divider(),
        SwitchRow(
          label: Phrases.kind(kind, s.language),
          value: !s.mutedKinds.contains(kind),
          onChanged: (on) => update(
            (s) => s.copyWith(
              mutedKinds: on
                  ? ({...s.mutedKinds}..remove(kind))
                  : {...s.mutedKinds, kind},
            ),
          ),
        ),
      ],
    ];
  }

  List<Widget> _emergency(BuildContext context) {
    final s = controller.settings;
    final update = controller.update;
    final copy = context.copy;
    return [
      Text(copy.emergencySettingsNote, style: context.type.small),
      const SizedBox(height: 18),
      _TextSetting(
        label: copy.contactName,
        value: s.emergencyContactName,
        keyboard: TextInputType.name,
        onChanged: (v) => update((s) => s.copyWith(emergencyContactName: v)),
      ),
      const SizedBox(height: 14),
      _TextSetting(
        label: copy.contactPhone,
        value: s.emergencyContactPhone,
        keyboard: TextInputType.phone,
        onChanged: (v) => update((s) => s.copyWith(emergencyContactPhone: v)),
      ),
      const Divider(height: 44),
      SwitchRow(
        label: copy.detectDrop,
        value: s.fallDetection,
        onChanged: (v) => update((s) => s.copyWith(fallDetection: v)),
      ),
      const SizedBox(height: 14),
      StepperRow(
        label: copy.countdown,
        valueText: copy.seconds(s.emergencyCountdownS),
        onDecrease: s.emergencyCountdownS <= 15
            ? null
            : () => update(
                (s) =>
                    s.copyWith(emergencyCountdownS: s.emergencyCountdownS - 15),
              ),
        onIncrease: s.emergencyCountdownS >= 60
            ? null
            : () => update(
                (s) =>
                    s.copyWith(emergencyCountdownS: s.emergencyCountdownS + 15),
              ),
      ),
    ];
  }

  List<Widget> _cane(BuildContext context) => [
    SwitchRow(
      label: context.copy.useDemo,
      value: controller.sim != null,
      onChanged: (v) => controller.update((s) => s.copyWith(demoMode: v)),
    ),
    if (controller.services.sensorLink != null) ...[
      const Divider(height: 40),
      _PairingSection(controller: controller),
    ],
  ];
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.title,
    required this.controller,
    required this.children,
  });

  final String title;
  final AppController controller;
  final List<Widget> Function(BuildContext context) children;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Insets.page - 12,
              Insets.screenTop,
              Insets.page,
              0,
            ),
            child: PageHeader(
              leading: const BackButton(),
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  textHeightBehavior: const TextHeightBehavior(
                    applyHeightToFirstAscent: false,
                    applyHeightToLastDescent: false,
                  ),
                  style: context.type.title,
                ),
              ),
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) => ListView(
                padding: const EdgeInsets.fromLTRB(
                  Insets.page,
                  Insets.screenTop,
                  Insets.page,
                  Insets.screenBottom + 12,
                ),
                children: children(context),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _LanguageRow extends StatelessWidget {
  const _LanguageRow({required this.value, required this.onChanged});
  final AppLanguage value;
  final ValueChanged<AppLanguage> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.type;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        Text(context.copy.language, style: t.heading),
        Semantics(
          label: context.copy.language,
          child: Material(
            color: c.raised,
            shape: const StadiumBorder(),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<AppLanguage>(
                value: value,
                itemHeight: 52,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                style: t.label,
                dropdownColor: c.raised,
                borderRadius: BorderRadius.circular(18),
                icon: Icon(Icons.expand_more_rounded, color: c.ink),
                items: [
                  DropdownMenuItem(
                    value: AppLanguage.ko,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(context.copy.languageKorean),
                    ),
                  ),
                  DropdownMenuItem(
                    value: AppLanguage.en,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(context.copy.languageEnglish),
                    ),
                  ),
                ],
                onChanged: (language) {
                  if (language != null) onChanged(language);
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 28, 4, 10),
    child: Semantics(
      header: true,
      child: Text(text, style: context.type.label),
    ),
  );
}

class _Rows extends StatelessWidget {
  const _Rows(this.rows);
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (i, row) in rows.indexed) ...[
        if (i > 0) const Divider(indent: 40),
        row,
      ],
    ],
  );
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.summary,
  });

  final IconData icon;
  final String title;
  final String? summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.type;
    return Semantics(
      button: true,
      label: summary == null ? title : '$title. $summary',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(Insets.radiusSmall),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Insets.tap + 6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 26,
                    child: Icon(icon, size: 24, color: c.accentInk),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: t.bodyStrong),
                        if (summary != null) ...[
                          const SizedBox(height: 2),
                          Text(summary!, style: t.small),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 26,
                    color: c.inkMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PairingSection extends StatefulWidget {
  const _PairingSection({required this.controller});
  final AppController controller;

  @override
  State<_PairingSection> createState() => _PairingSectionState();
}

class _PairingSectionState extends State<_PairingSection> {
  late final _ssid = TextEditingController(
    text: widget.controller.pairing.cameraSsid,
  );
  late final _passphrase = TextEditingController(
    text: widget.controller.pairing.cameraPassphrase,
  );
  final _code = TextEditingController();

  CanePairing get _draft => widget.controller.pairing.copyWith(
    cameraSsid: _ssid.text.trim(),
    cameraPassphrase: _passphrase.text,
  );

  @override
  void dispose() {
    _ssid.dispose();
    _passphrase.dispose();
    _code.dispose();
    super.dispose();
  }

  void _useCode(String text) {
    final scanned = CanePairing.parseSetupCode(text);
    if (scanned == null) return;
    setState(() {
      _ssid.text = scanned.cameraSsid;
      _passphrase.text = scanned.cameraPassphrase;
      _code.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final saved = widget.controller.pairing;
    final draft = _draft;
    final problem = draft.cameraProblem;
    final changed = draft != saved;
    Widget field(
      String label,
      TextEditingController text,
      TextInputType keyboard, {
      ValueChanged<String>? onChanged,
    }) => TextField(
      controller: text,
      keyboardType: keyboard,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: TextInputAction.done,
      style: t.body,
      onChanged: onChanged ?? (_) => setState(() {}),
      decoration: InputDecoration(labelText: label),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.copy.yourCaneNote, style: t.small),
        const SizedBox(height: 14),
        field(context.copy.cameraWifiName, _ssid, TextInputType.text),
        const SizedBox(height: 12),
        field(
          context.copy.cameraWifiPassword,
          _passphrase,
          TextInputType.visiblePassword,
        ),
        const SizedBox(height: 12),
        field(
          context.copy.setupCode,
          _code,
          TextInputType.url,
          onChanged: _useCode,
        ),
        const SizedBox(height: 6),
        Text(
          (problem == null
                  ? null
                  : localizedDiagnostic(problem, context.language)) ??
              (changed ? context.copy.notSaved : context.copy.joinWifiNote),
          style: t.small,
        ),
        const SizedBox(height: 10),
        BigButton(
          label: context.copy.saveWifi,
          icon: Icons.wifi_rounded,
          onPressed: problem != null || !changed
              ? null
              : () => widget.controller.updatePairing((_) => draft),
        ),
        const SizedBox(height: 18),
        Text(
          saved.sensorDeviceId == null
              ? context.copy.sensorRememberFirst
              : context.copy.sensorRemembered,
          style: t.small,
        ),
        if (saved.sensorDeviceId != null) ...[
          const SizedBox(height: 10),
          BigButton(
            label: context.copy.forgetSensor,
            hint: context.copy.forgetSensorHint,
            icon: Icons.link_off_rounded,
            onPressed: () =>
                widget.controller.updatePairing((p) => p.withSensor(null)),
          ),
        ],
      ],
    );
  }
}

class _TextSetting extends StatefulWidget {
  const _TextSetting({
    required this.label,
    required this.value,
    required this.onChanged,
    required this.keyboard,
  });

  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final TextInputType keyboard;

  @override
  State<_TextSetting> createState() => _TextSettingState();
}

class _TextSettingState extends State<_TextSetting> {
  late final _text = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(_TextSetting old) {
    super.didUpdateWidget(old);
    if (widget.value != _text.text) _text.text = widget.value;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    keyboardType: widget.keyboard,
    textInputAction: TextInputAction.done,
    style: context.type.body,
    onChanged: widget.onChanged,
    decoration: InputDecoration(labelText: widget.label),
  );
}
