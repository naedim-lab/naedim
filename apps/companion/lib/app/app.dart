import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/model/events.dart';
import '../core/model/settings.dart';
import '../l10n/copy.dart';
import '../ui/screens/emergency_screen.dart';
import '../ui/screens/onboarding_screen.dart';
import '../ui/shell.dart';
import '../ui/theme.dart';
import 'controller.dart';

class NaedimApp extends StatefulWidget {
  const NaedimApp({super.key, required this.controller, this.initialTab = 0});
  final AppController controller;
  final int initialTab;

  @override
  State<NaedimApp> createState() => _NaedimAppState();
}

class _NaedimAppState extends State<NaedimApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    // Register before MaterialApp so this observer handles Android Back first.
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Future<bool> didPopRoute() async =>
      widget.controller.engine.emergency is! NoEmergency;

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) =>
      widget.controller.engine.emergency is! NoEmergency;

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {}

  @override
  void handleCommitBackGesture() {}

  @override
  void handleCancelBackGesture() {}

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final settings = controller.settings;
        return MaterialApp(
          onGenerateTitle: (context) => context.copy.appName,
          locale: Locale(settings.language.code),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          debugShowCheckedModeBanner: false,
          theme: buildTheme(CaneColors.light),
          darkTheme: buildTheme(CaneColors.dark),
          themeMode: switch (settings.theme) {
            ThemeChoice.system => ThemeMode.system,
            ThemeChoice.dark => ThemeMode.dark,
            ThemeChoice.light => ThemeMode.light,
          },
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            maxScaleFactor: 2.0,
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: Theme.of(context).brightness == Brightness.dark
                  ? SystemUiOverlayStyle.light.copyWith(
                      statusBarColor: Colors.transparent,
                      systemNavigationBarColor: CaneColors.dark.surface,
                      systemNavigationBarIconBrightness: Brightness.light,
                    )
                  : SystemUiOverlayStyle.dark.copyWith(
                      statusBarColor: Colors.transparent,
                      systemNavigationBarColor: CaneColors.light.surface,
                      systemNavigationBarIconBrightness: Brightness.dark,
                    ),
              child: ListenableBuilder(
                listenable: controller.engine,
                builder: (context, _) {
                  final inEmergency =
                      controller.engine.emergency is! NoEmergency;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      Offstage(
                        offstage: inEmergency,
                        child: ExcludeSemantics(
                          excluding: inEmergency,
                          child: FocusScope(
                            canRequestFocus: !inEmergency,
                            descendantsAreFocusable: !inEmergency,
                            descendantsAreTraversable: !inEmergency,
                            child: TickerMode(
                              enabled: !inEmergency,
                              child: child!,
                            ),
                          ),
                        ),
                      ),
                      if (inEmergency)
                        FocusScope(
                          autofocus: true,
                          child: EmergencyScreen(engine: controller.engine),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
          home: settings.onboarded
              ? Shell(controller: controller, initialTab: widget.initialTab)
              : OnboardingScreen(controller: controller),
        );
      },
    );
  }
}
