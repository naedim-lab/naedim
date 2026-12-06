import 'dart:convert';
import 'dart:io';

/// Generate ARB and Dart localizations from the source JSON files.
Future<void> main() async {
  final directory = Directory('lib/l10n');
  final english = jsonDecode(
    File('${directory.path}/en.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final keys = english.keys.where((key) => !key.startsWith('@')).toSet();
  final placeholder = RegExp(r'\{(\w+)\}');
  final output = Directory('${directory.path}/arb')
    ..createSync(recursive: true);
  for (final language in ['en', 'ko']) {
    final catalog = jsonDecode(
      File('${directory.path}/$language.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final translatedKeys = catalog.keys
        .where((key) => !key.startsWith('@'))
        .toSet();
    if (keys.difference(translatedKeys).isNotEmpty ||
        translatedKeys.difference(keys).isNotEmpty) {
      throw StateError(
        '$language.json keys differ from en.json. Missing: ${keys.difference(translatedKeys)}. Extra: ${translatedKeys.difference(keys)}',
      );
    }
    for (final key in keys) {
      final value = catalog[key];
      if (value is! String || value.trim().isEmpty) {
        throw StateError('$language.json: $key must be a nonempty string');
      }
      Set<String> arguments(String text) =>
          placeholder.allMatches(text).map((match) => match[1]!).toSet();
      final expected = arguments(english[key] as String);
      final actual = arguments(value);
      if (actual.difference(expected).isNotEmpty ||
          expected.difference(actual).isNotEmpty) {
        throw StateError(
          '$language.json: $key placeholders differ from en.json',
        );
      }
    }
    File('${output.path}/app_$language.arb').writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(catalog)}\n',
    );
  }
  final flutter = Platform.environment['FLUTTER'] ?? 'flutter';
  final result = await Process.start(flutter, [
    'gen-l10n',
  ], mode: ProcessStartMode.inheritStdio);
  exitCode = await result.exitCode;
}
