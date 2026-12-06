import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/core/sim/sim_world.dart';

import '../support/harness.dart';

final _distance = RegExp(
  r'\d+([.,]\d+)?\s*(m\b|meters?|metres?|feet|foot|ft\b|미터|피트)',
);

void main() {
  for (final language in AppLanguage.values) {
    for (final unit in DistanceUnit.values) {
      test('no spoken distance (${language.name}, ${unit.name})', () {
        for (final scenario in SimScenario.all) {
          final h = Harness(
            scenario: scenario,
            settings: CaneSettings(language: language, unit: unit),
          );
          final scenes = <String>[];
          for (var i = 0; i < 30; i++) {
            h.run(const Duration(seconds: 2));
            scenes.add(h.engine.describeScene());
          }
          expect(h.speech.texts, isNotEmpty);
          for (final text in [...h.speech.texts, ...scenes]) {
            expect(
              _distance.hasMatch(text),
              isFalse,
              reason: '"$text" in ${scenario.id}: speak what and where only',
            );
          }
          h.engine.dispose();
        }
      });
    }
  }
}
