import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/model/settings.dart';

void main() {
  test('model choice persists and defaults to Sidewalk', () {
    expect(const CaneSettings().visionModel, VisionModel.sidewalk);
    expect(
      CaneSettings.fromJson({'visionModel': 'efficientDet'}).visionModel,
      VisionModel.sidewalk,
    );
    final indoor = const CaneSettings().copyWith(
      visionModel: VisionModel.indoor,
    );
    expect(
      CaneSettings.fromJson(indoor.toJson()).visionModel,
      VisionModel.indoor,
    );
  });
}
