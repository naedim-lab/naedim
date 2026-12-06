import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/controller.dart';
import 'screens/overview_screen.dart';
import 'screens/guide_screen.dart';
import 'screens/settings_screen.dart';
import 'theme.dart';

class Shell extends StatefulWidget {
  const Shell({super.key, required this.controller, this.initialTab = 0});
  final AppController controller;
  final int initialTab;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  late int _tab = widget.initialTab;

  void _openOverview() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => _NeutralPage(
          child: OverviewScreen(
            engine: widget.controller.engine,
            onBack: () => Navigator.of(routeContext).pop(),
            onOpenSettings: _openSettings,
          ),
        ),
      ),
    );
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => _NeutralPage(
          child: SettingsScreen(
            controller: widget.controller,
            onBack: () => Navigator.of(routeContext).pop(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final engine = controller.engine;
        return ListenableBuilder(
          listenable: engine,
          builder: (context, _) {
            final c = context.colors;
            final stage = c.stage(
              _tab == 0 ? guideTone(engine) : GuideTone.neutral,
            );
            final icons = stage.iconBrightness;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value:
                  (icons == Brightness.light
                          ? SystemUiOverlayStyle.light
                          : SystemUiOverlayStyle.dark)
                      .copyWith(
                        statusBarColor: Colors.transparent,
                        systemNavigationBarColor: stage.bg,
                        systemNavigationBarIconBrightness: icons,
                        systemNavigationBarContrastEnforced: false,
                      ),
              child: Scaffold(
                backgroundColor: stage.bg,
                body: ColoredBox(
                  color: stage.bg,
                  child: SafeArea(
                    bottom: _tab != 0,
                    child: switch (_tab) {
                      1 => OverviewScreen(
                        engine: engine,
                        onBack: () => setState(() => _tab = 0),
                        onOpenSettings: _openSettings,
                      ),
                      2 => SettingsScreen(
                        controller: controller,
                        onBack: () => setState(() => _tab = 0),
                      ),
                      _ => GuideScreen(
                        controller: controller,
                        onOpenCane: _openOverview,
                        onOpenSettings: _openSettings,
                      ),
                    },
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _NeutralPage extends StatelessWidget {
  const _NeutralPage({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final icons = c.isDark ? Brightness.light : Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value:
          (icons == Brightness.light
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark)
              .copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: c.bg,
                systemNavigationBarIconBrightness: icons,
                systemNavigationBarContrastEnforced: false,
              ),
      child: Scaffold(
        backgroundColor: c.bg,
        body: SafeArea(child: child),
      ),
    );
  }
}
