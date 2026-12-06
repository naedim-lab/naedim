import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:naedim/core/guidance/engine.dart';
import 'package:naedim/core/guidance/phrases.dart';
import 'package:naedim/core/model/hazard.dart';
import 'package:naedim/core/model/settings.dart';
import 'package:naedim/core/perception/detection.dart';
import 'package:naedim/core/perception/detection_model.dart';
import 'package:naedim/core/perception/geometry.dart';

const _points = 5456;
const _row = 35;

D0Contract _contract({bool channelsLast = true}) => D0Contract(
  [
    DetectionTensor(
      'in',
      channelsLast ? [1, 512, 512, 3] : [1, 3, 512, 512],
      'float32',
    ),
  ],
  [
    const DetectionTensor('out', [1, _points, _row], 'float32'),
  ],
);

Float32List _empty() {
  final raw = Float32List(_points * _row);
  for (var i = 0; i < _points; i++) {
    raw.fillRange(i * _row, i * _row + 29, -10);
    raw[i * _row + 33] = -10;
  }
  return raw;
}

void _hit(
  Float32List raw,
  int gx,
  int gy,
  int cls, {
  double logit = 5,
  List<double> ltrb = const [20, 40, 20, 40],
  double distanceM = 2,
}) {
  final o = (gy * 64 + gx) * _row;
  raw[o + cls] = logit;
  raw.setAll(o + 29, ltrb);
  raw[o + 33] = logit;
  raw[o + 34] = math.log(distanceM);
}

void main() {
  test('class order and camera match the bundled export metadata', () {
    for (final model in VisionModel.values) {
      final family = d0Family(model);
      final meta = jsonDecode(
        File(family.metadataAsset).readAsStringSync(),
      ) as Map<String, Object?>;
      expect(meta['class_names'], family.classNames, reason: model.name);
      expect(meta['train_camera_fx_fhd_px'], family.trainFocalPx);
      expect(File('assets/models/${model.filename}').existsSync(), isTrue);
    }
  });

  test('every hazard class has a Korean name', () {
    for (final family in [sidewalkD0, indoorD0]) {
      for (var i = 0; i < family.classNames.length; i++) {
        final label = family.label(i);
        final cls = hazardClasses[label];
        if (cls == null &&
            ['monitor', 'laptop'].contains(label) &&
            identical(family, indoorD0)) {
          continue;
        }
        expect(cls, isNotNull, reason: label);
        final generic = Phrases.label('', cls!.kind, AppLanguage.ko);
        if (cls.kind == HazardKind.streetFixture ||
            cls.kind == HazardKind.seating) {
          expect(
            Phrases.label(label, cls.kind, AppLanguage.ko),
            isNot(generic),
            reason: label,
          );
        }
      }
    }
  });

  test('indoor names and distances use the indoor camera', () {
    const rows = 21;
    final raw = Float32List(_points * rows);
    for (var i = 0; i < _points; i++) {
      raw.fillRange(i * rows, i * rows + 15, -10);
      raw[i * rows + 19] = -10;
    }
    final o = (20 * 64 + 10) * rows;
    raw[o + indoorClassNames.indexOf('cabinet_shelf')] = 5;
    raw.setAll(o + 15, const [20.0, 40.0, 20.0, 40.0]);
    raw[o + 19] = 5;
    raw[o + 20] = math.log(2);
    final contract = D0Contract(
      [
        const DetectionTensor('in', [1, 512, 512, 3], 'float32'),
      ],
      [
        const DetectionTensor('out', [1, _points, rows], 'float32'),
      ],
      family: indoorD0,
    );
    final d = decodeD0(raw, contract, Letterbox(512, 512, 512)).single;
    expect(d.label, 'shelf');
    expect(d.modelDistanceM, closeTo(2.1624, 1e-4));
    expect(
      () => D0Contract(
        [
          const DetectionTensor('in', [1, 512, 512, 3], 'float32'),
        ],
        [
          const DetectionTensor('out', [1, _points, _row], 'float32'),
        ],
        family: indoorD0,
      ),
      throwsFormatException,
    );
  });

  test('contract takes NHWC or NCHW float32 and rejects the rest', () {
    expect(_contract().channelsLast, isTrue);
    expect(_contract(channelsLast: false).channelsLast, isFalse);
    const out = [
      DetectionTensor('out', [1, _points, _row], 'float32'),
    ];
    expect(
      () => D0Contract([
        const DetectionTensor('in', [1, 512, 512, 3], 'uint8'),
      ], out),
      throwsFormatException,
    );
    expect(
      () => D0Contract(
        [
          const DetectionTensor('in', [1, 512, 512, 3], 'float32'),
        ],
        [
          const DetectionTensor('out', [1, _points, 34], 'float32'),
        ],
      ),
      throwsFormatException,
    );
  });

  test('decodes a point through the letterbox and suppresses overlaps', () {
    final raw = _empty();
    _hit(raw, 10, 20, 15);
    _hit(raw, 11, 20, 15, logit: 3);
    // Scaling to 512 × 384 leaves 64 px of padding above and below.
    final found = decodeD0(raw, _contract(), Letterbox(640, 480, 512));
    expect(found, hasLength(1));
    final d = found.single;
    expect(d.label, 'person');
    expect(d.score, closeTo(0.993307, 1e-6));
    expect(d.box.left, closeTo(80 / 640, 1e-6));
    expect(d.box.top, closeTo(75 / 480, 1e-6));
    expect(d.box.right, closeTo(130 / 640, 1e-6));
    expect(d.box.bottom, closeTo(175 / 480, 1e-6));
    expect(d.modelDistanceM, closeTo(2 * 1920 / 1399, 1e-4));
  });

  test('names come from the spoken map and crops map back', () {
    final raw = _empty();
    _hit(raw, 10, 20, sidewalkClassNames.indexOf('tree_trunk'));
    final found = decodeD0(
      raw,
      _contract(channelsLast: false),
      Letterbox(512, 512, 512),
      crop: const Rect.fromLTWH(0.5, 0, 0.5, 1),
    );
    final d = found.single;
    expect(d.label, 'tree');
    expect(d.box.left, closeTo(0.5 + 64 / 512 * 0.5, 1e-6));
    // Halving the field of view doubles the focal length in input pixels.
    expect(d.modelDistanceM, closeTo(2 * 2 * 1920 / 1399, 1e-4));
  });

  test('cropping moves neither the box nor the distance', () {
    // The crop doubles the box size in input pixels, halving the model's distance estimate.
    const crop = GuidanceEngine.streamCrop;
    const projector = CameraProjector(
      geometry: CaneGeometry.caneTip,
      minScore: 0.35,
    );
    final whole = _empty();
    _hit(whole, 32, 32, 15, ltrb: const [36, 52, 28, 44]);
    final cropped = _empty();
    _hit(cropped, 32, 32, 15, ltrb: const [68, 100, 60, 92], distanceM: 1);
    final a = decodeD0(whole, _contract(), Letterbox(320, 240, 512)).single;
    final b = decodeD0(
      cropped,
      _contract(),
      Letterbox(160, 144, 512),
      crop: crop,
    ).single;
    expect(
      a.box,
      rectMoreOrLessEquals(
        const Rect.fromLTRB(140 / 320, 90 / 240, 180 / 320, 150 / 240),
        epsilon: 1e-6,
      ),
    );
    // Integer padding can shift the box by up to one input pixel.
    expect(b.box, rectMoreOrLessEquals(a.box, epsilon: 0.002));
    expect(b.modelDistanceM, closeTo(a.modelDistanceM!, 1e-6));
    expect(
      projector.estimateDistanceM(b),
      closeTo(projector.estimateDistanceM(a)!, 1e-6),
    );
    Detection plain(Detection d) =>
        Detection(label: d.label, score: d.score, box: d.box);
    expect(
      projector.estimateDistanceM(plain(b)),
      closeTo(projector.estimateDistanceM(plain(a))!, 0.05),
    );
    expect(crop.width * 320, 160);
    expect(crop.height * 240, closeTo(144, 1e-9));
  });

  test('an empty scene is empty and a broken output throws', () {
    expect(decodeD0(_empty(), _contract(), Letterbox(4, 3, 512)), []);
    final raw = _empty()..[7] = double.nan;
    expect(
      () => decodeD0(raw, _contract(), Letterbox(4, 3, 512)),
      throwsStateError,
    );
    expect(
      () => decodeD0(Float32List(10), _contract(), Letterbox(4, 3, 512)),
      throwsStateError,
    );
  });

  test('projector prefers the model distance, scaled for the lens', () {
    const projector = CameraProjector(
      geometry: CaneGeometry(cameraHFovDeg: 60, cameraVFovDeg: 75),
      minScore: 0.35,
    );
    final seen = projector
        .project([
          const Detection(
            label: 'bollard',
            score: 0.4,
            box: Rect.fromLTRB(0.45, 0.6, 0.55, 0.9),
            modelDistanceM: 2,
          ),
        ])
        .single
        .observation;
    expect(seen.distanceM, closeTo(1.909859, 1e-6));
    expect(seen.distanceIsEstimate, isTrue);
  });
}
