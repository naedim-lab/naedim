import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../app/controller.dart';
import '../core/model/settings.dart';

class PrefsSettingsStore implements SettingsStore {
  static const _key = 'settings.v1';

  @override
  Future<CaneSettings> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return const CaneSettings();
      return CaneSettings.fromJson(jsonDecode(raw) as Map<String, Object?>);
    } catch (_) {
      return const CaneSettings();
    }
  }

  @override
  Future<void> save(CaneSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(settings.toJson()));
  }
}
