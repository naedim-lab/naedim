import 'package:flutter/material.dart';

import 'app/app.dart';
import 'app/controller.dart';
import 'platform/detector_check.dart';
import 'platform/platform_services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = PrefsSettingsStore();
  final settings = await store.load();
  final services = await buildPlatformServices(language: settings.language);
  final controller = AppController(
    store: store,
    services: services,
    settings: settings,
    pairing: await services.pairingStore.load(),
  );
  runApp(NaedimApp(controller: controller));
  runDetectorCheck();
}
