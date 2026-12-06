import 'package:flutter/material.dart';

import 'app/app.dart';
import 'app/controller.dart';
import 'platform/prefs_settings_store.dart';
import 'platform/tts_speech.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = PrefsSettingsStore();
  final settings = await store.load();
  final controller = AppController(
    store: store,
    services: Services(speech: TtsSpeech()),
    settings: settings,
  );
  runApp(_PhoneFrame(child: NaedimApp(controller: controller)));
}

class _PhoneFrame extends StatelessWidget {
  const _PhoneFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQueryData.fromView(View.of(context));
    if (media.size.width < 600) return MediaQuery(data: media, child: child);
    final phone = Size(412, (media.size.height - 32).clamp(640.0, 892.0));
    return ColoredBox(
      color: const Color(0xFF05061A),
      child: Center(
        child: ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(36)),
          child: SizedBox.fromSize(
            size: phone,
            child: MediaQuery(
              data: media.copyWith(size: phone, padding: EdgeInsets.zero),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
