import '../../l10n/copy.dart';

import 'package:flutter/material.dart';

import '../../app/controller.dart';
import '../theme.dart';
import '../widgets/brand_mark.dart';
import '../widgets/cane_status.dart';
import '../widgets/controls.dart';
import '../widgets/pad_test.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0;
  final _name = TextEditingController();
  final _phone = TextEditingController();

  static const _steps = 4;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _next() {
    if (_step < _steps - 1) {
      setState(() => _step++);
      return;
    }
    widget.controller.update(
      (s) => s.copyWith(
        onboarded: true,
        emergencyContactName: _name.text.trim(),
        emergencyContactPhone: _phone.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final t = context.type;
    final c = context.colors;
    final realAvailable = controller.services.sensorLink != null;

    final (
      String title,
      String? body,
      Widget extra,
      String action,
    ) = switch (_step) {
      0 => (
        context.copy.welcomeTitle,
        null,
        _Points([
          (Icons.height_rounded, context.copy.welcomeOverhead),
          (Icons.radar_rounded, context.copy.welcomeObstacles),
          (Icons.swap_horiz_rounded, context.copy.welcomeSweep),
        ]),
        context.copy.continueAction,
      ),
      1 => (
        context.copy.padIntro,
        context.copy.padIntroNote,
        PadTest(engine: controller.engine),
        context.copy.continueAction,
      ),
      2 => (
        context.copy.connectCane,
        realAvailable || controller.sim != null
            ? context.copy.connectIntro
            : context.copy.noBluetooth,
        ListenableBuilder(
          listenable: Listenable.merge([
            controller.engine,
            controller.engine.sensor.state,
            controller.engine.camera.state,
            controller.engine.sensor.status,
            controller.engine.camera.status,
            controller.engine.sensor.error,
            controller.engine.camera.error,
          ]),
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              UnitStatusRow(
                link: controller.engine.sensor,
                alive: controller.engine.sensorAlive,
                icon: Icons.sensors_rounded,
              ),
              const Divider(),
              UnitStatusRow(
                link: controller.engine.camera,
                alive: controller.engine.cameraAlive,
                icon: Icons.videocam_rounded,
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: c.accentInk,
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  onPressed: () {
                    controller.update((s) => s.copyWith(demoMode: true));
                    _next();
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          context.copy.tryWithoutCane,
                          style: t.small.copyWith(
                            color: c.accentInk,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      ExcludeSemantics(
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          size: 18,
                          color: c.accentInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        context.copy.continueAction,
      ),
      _ => (
        context.copy.contactTitle,
        context.copy.contactIntro,
        Column(
          children: [
            TextField(
              controller: _name,
              style: t.body,
              keyboardType: TextInputType.name,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(labelText: context.copy.contactName),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phone,
              style: t.body,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(labelText: context.copy.contactPhone),
            ),
          ],
        ),
        context.copy.finish,
      ),
    };

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(color: context.colors.bg),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Insets.page,
              16,
              Insets.page,
              20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const ExcludeSemantics(child: BrandMark()),
                    const Spacer(),
                    Semantics(
                      label: context.copy.stepPosition(_step + 1, _steps),
                      child: ExcludeSemantics(
                        child: Row(
                          children: [
                            for (var i = 0; i < _steps; i++)
                              Container(
                                width: i == _step ? 28 : 10,
                                height: 10,
                                margin: const EdgeInsets.only(left: 6),
                                decoration: BoxDecoration(
                                  color: i <= _step ? c.accentInk : c.raised,
                                  borderRadius: BorderRadius.circular(999),
                                  border: i <= _step
                                      ? null
                                      : Border.all(color: c.control),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(top: 44, bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(title, style: t.display),
                        ),
                        if (body != null) ...[
                          const SizedBox(height: 16),
                          Text(body, style: t.body.copyWith(color: c.inkMuted)),
                        ],
                        const SizedBox(height: 28),
                        extra,
                      ],
                    ),
                  ),
                ),
                BigButton(
                  label: action,
                  tone: ButtonTone.primary,
                  height: 72,
                  onPressed: _next,
                ),
                const SizedBox(height: 10),
                BigButton(
                  label: _step == 0
                      ? context.copy.skipSetup
                      : context.copy.back,
                  onPressed: _step == 0
                      ? () => controller.update(
                          (s) => s.copyWith(onboarded: true),
                        )
                      : () => setState(() => _step--),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Points extends StatelessWidget {
  const _Points(this.points);
  final List<(IconData, String)> points;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (icon, text) in points)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: context.colors.accent,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: context.colors.onAccent, size: 28),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(child: Text(text, style: context.type.bodyStrong)),
            ],
          ),
        ),
    ],
  );
}
