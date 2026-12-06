import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/services/outputs.dart';
import '../core/model/settings.dart';
import '../l10n/copy.dart';

/// The system SMS composer requires a person to send the message.
class SmsDispatcher implements EmergencyDispatcher {
  static const _fresh = Duration(minutes: 2);

  static const _locateWithin = Duration(seconds: 6);

  @override
  Future<void> prepare() async {
    try {
      if (await Geolocator.checkPermission() == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }
    } catch (_) {}
  }

  @override
  Future<DispatchResult> dispatch({
    required String name,
    required String phone,
    required String reason,
    AppLanguage language = AppLanguage.en,
    bool Function()? stillWanted,
  }) async {
    if (phone.trim().isEmpty) return DispatchResult.noContact;
    final copy = copyFor(language);
    final where = await _locate(language)
        .timeout(_locateWithin, onTimeout: () => null);
    if (stillWanted != null && !stillWanted()) return DispatchResult.failed;
    final body = copy.automaticMessage(
      reason,
      where ?? copy.locationUnavailable,
    );
    final uri = Uri(
      scheme: 'sms',
      path: phone.replaceAll(RegExp(r'[^0-9+]'), ''),
      queryParameters: {'body': body},
    );
    try {
      final ok = await launchUrl(uri);
      return ok ? DispatchResult.sent : DispatchResult.failed;
    } catch (_) {
      return DispatchResult.failed;
    }
  }

  Future<String?> _locate(AppLanguage language) async {
    final copy = copyFor(language);
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      Position? last;
      try {
        last = await Geolocator.getLastKnownPosition();
      } catch (_) {}
      final now = DateTime.now();
      if (last != null && now.difference(last.timestamp) <= _fresh) {
        return copy.currentLocation(_link(last));
      }
      try {
        final current = await Geolocator.getCurrentPosition().timeout(
          const Duration(seconds: 5),
        );
        return copy.currentLocation(_link(current));
      } catch (_) {
        if (last == null) return null;
        final minutes = now.difference(last.timestamp).inMinutes;
        final age = minutes < 90
            ? copy.minutes(minutes)
            : copy.hours((minutes / 60).round());
        return copy.lastLocation(age, _link(last));
      }
    } catch (_) {
      return null;
    }
  }

  String _link(Position p) =>
      'https://maps.google.com/?q=${p.latitude.toStringAsFixed(5)},'
      '${p.longitude.toStringAsFixed(5)}';
}
