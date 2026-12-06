import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:naedim/app/controller.dart';
import 'package:naedim/core/guidance/engine.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/core/perception/detection.dart';
import 'package:naedim/platform/phone_camera_link.dart';

import '../support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('live phone frames continue across model changes', () async {
    var espConnections = 0;
    final phones = <FakeCameraLink>[];
    final models = <VisionModel>[];
    final detectors = <ScriptedDetector>[];
    final store = MemorySettingsStore();
    final services = Services(
      sensorLink: (_) => FakeSensorLink(),
      cameraLink: (_) {
        espConnections++;
        return FakeCameraLink();
      },
      phoneCameraLink: (_) {
        final phone = FakeCameraLink();
        phones.add(phone);
        return phone;
      },
      modelDetector: (model) {
        models.add(model);
        final detector = ScriptedDetector();
        detectors.add(detector);
        return detector;
      },
    );
    final c = AppController(
      store: store,
      services: services,
      settings: const CaneSettings(),
      autoTick: false,
    );
    c.engine.start();
    c.selectPhoneCamera(true);
    expect(c.usingPhoneCamera, isTrue);
    expect(c.sim, isNull);
    expect(c.engine.running, isFalse);
    expect(espConnections, 0);
    c.engine.start();
    phones.last.frame.add(CameraFrame(seq: 1, jpeg: Uint8List(1)));
    await Future<void>.delayed(Duration.zero);
    c.tick();
    expect(detectors.last.calls, 1);
    expect(detectors.last.crops, [null]);
    expect(c.engine.activeStreamCrop, isNull);
    expect(c.engine.sensorAlive, isFalse);
    expect(c.engine.tofAnalysis.pathGroundSeen, isFalse);
    c.update((s) => s.copyWith(visionModel: VisionModel.indoor));
    expect(models, [VisionModel.sidewalk, VisionModel.indoor]);
    expect(phones, hasLength(2));
    expect(c.usingPhoneCamera, isTrue);
    expect(espConnections, 0);
    c.selectPhoneCamera(false);
    expect(c.usingPhoneCamera, isFalse);
    expect(espConnections, 1);
    expect(c.engine.activeStreamCrop, GuidanceEngine.streamCrop);
    c.dispose();
    final relaunched = AppController(
      store: store,
      services: services,
      settings: await store.load(),
      autoTick: false,
    );
    expect(relaunched.usingPhoneCamera, isFalse);
    expect(espConnections, 2);
    relaunched.dispose();
  });

  test(
    'native phone decoder preserves EXIF rotation and aspect ratio',
    () async {
      final small = img.Image(width: 40, height: 20);
      small.exif.imageIfd.orientation = 6;
      final smallOutput = img.decodeJpg(
        await preparePhoneJpeg(Uint8List.fromList(img.encodeJpg(small))),
      )!;
      expect((smallOutput.width, smallOutput.height), (20, 40));
      final photo = img.Image(width: 640, height: 480);
      photo.exif.imageIfd.orientation = 6;
      final output = await preparePhoneJpeg(
        Uint8List.fromList(img.encodeJpg(photo)),
      );
      final decoded = img.decodeJpg(output)!;
      expect(decoded.width, 240);
      expect(decoded.height, 320);
      expect(decoded.exif.imageIfd.orientation, isNull);
      await expectLater(preparePhoneJpeg(Uint8List(0)), throwsException);
    },
  );
}
