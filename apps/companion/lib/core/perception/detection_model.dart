import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect;

import '../model/settings.dart';
import 'detection.dart';

class DetectionTensor {
  const DetectionTensor(this.name, this.shape, this.type);
  final String name, type;
  final List<int> shape;
}

const sidewalkClassNames = [
  'barricade',
  'bench',
  'bicycle',
  'bollard',
  'bus',
  'car',
  'carrier',
  'cat',
  'chair',
  'dog',
  'fire_hydrant',
  'kiosk',
  'motorcycle',
  'movable_signage',
  'parking_meter',
  'person',
  'pole',
  'potted_plant',
  'power_controller',
  'scooter',
  'stop',
  'stroller',
  'table',
  'traffic_light',
  'traffic_light_controller',
  'traffic_sign',
  'tree_trunk',
  'truck',
  'wheelchair',
];

const indoorClassNames = [
  'person',
  'chair',
  'table_desk',
  'whiteboard_screen',
  'monitor_screen',
  'laptop',
  'door',
  'cabinet_shelf',
  'sofa_bench',
  'trash_bin',
  'box',
  'bag_backpack',
  'potted_plant',
  'printer',
  'bed',
];

/// Class order and training focal length must match the bundled model metadata.
class D0Family {
  const D0Family(
    this.metadataAsset,
    this.classNames,
    this.trainFocalPx, [
    this.spoken = const {},
  ]);
  final String metadataAsset;
  final List<String> classNames;
  final double trainFocalPx;
  final Map<String, String> spoken;

  String label(int cls) =>
      spoken[classNames[cls]] ?? classNames[cls].replaceAll('_', ' ');
}

const sidewalkD0 = D0Family(
  'assets/models/sidewalk_metadata.json',
  sidewalkClassNames,
  1399,
  {
    'carrier': 'cart',
    'movable_signage': 'sign board',
    'power_controller': 'utility box',
    'stop': 'bus stop',
    'traffic_light_controller': 'signal box',
    'tree_trunk': 'tree',
  },
);

const indoorD0 = D0Family(
  'assets/models/indoor_metadata.json',
  indoorClassNames,
  1775.8,
  {
    'table_desk': 'table',
    'whiteboard_screen': 'whiteboard',
    'monitor_screen': 'monitor',
    'cabinet_shelf': 'shelf',
    'sofa_bench': 'sofa',
    'bag_backpack': 'bag',
  },
);

D0Family d0Family(VisionModel model) => switch (model) {
  VisionModel.sidewalk => sidewalkD0,
  VisionModel.indoor => indoorD0,
};

class D0Contract {
  D0Contract(
    List<DetectionTensor> inputs,
    List<DetectionTensor> outputs, {
    this.family = sidewalkD0,
    this.inputSize = 512,
  }) {
    final input = inputs.length == 1 ? inputs.single : null;
    final shape = input?.shape.join(',');
    if (input == null || input.type != 'float32') {
      throw FormatException('Expected one float32 D0 model input');
    }
    if (shape == '1,$inputSize,$inputSize,3') {
      channelsLast = true;
    } else if (shape == '1,3,$inputSize,$inputSize') {
      channelsLast = false;
    } else {
      throw FormatException('Unsupported D0 input shape \$shape');
    }
    if (outputs.length != 1 ||
        outputs.single.type != 'float32' ||
        outputs.single.shape.join(',') !=
            '1,${d0Points(inputSize)},${classes + 6}') {
      throw const FormatException('Unsupported D0 output tensor');
    }
  }
  final D0Family family;
  final int inputSize;
  late final bool channelsLast;
  int get classes => family.classNames.length;
  int get rowLength => classes + 6;
}

const _strides = [8, 16, 32, 64, 128];

int d0Points(int inputSize) =>
    _strides.fold(0, (n, s) => n + (inputSize ~/ s) * (inputSize ~/ s));

class Letterbox {
  Letterbox(this.width, this.height, this.inputSize)
    : scale = inputSize / math.max(width, height) {
    resizedWidth = (width * scale).round();
    resizedHeight = (height * scale).round();
    padX = (inputSize - resizedWidth) ~/ 2;
    padY = (inputSize - resizedHeight) ~/ 2;
  }
  final int width, height, inputSize;
  final double scale;
  late final int resizedWidth, resizedHeight, padX, padY;
}

final _logMinM = math.log(0.3), _logMaxM = math.log(20.0);

double _sigmoid(double x) => 1 / (1 + math.exp(-x.clamp(-30.0, 30.0)));

/// Each stride 8–128 point encodes class logits, four input-pixel offsets, a centerness logit, and log distance.
List<Detection> decodeD0(
  Float32List raw,
  D0Contract contract,
  Letterbox box, {
  Rect? crop,
  double minScore = 0.35,
}) {
  const iouLimit = 0.45, maxCandidates = 300;
  final size = contract.inputSize;
  final classes = contract.classes;
  final row = contract.rowLength;
  if (raw.length != d0Points(size) * row) {
    throw StateError('Invalid detection output size');
  }
  final candidates = <_Candidate>[];
  var i = 0;
  for (final stride in _strides) {
    final grid = size ~/ stride;
    for (var gy = 0; gy < grid; gy++) {
      for (var gx = 0; gx < grid; gx++, i++) {
        final o = i * row;
        var best = 0;
        for (var c = 0; c < row; c++) {
          final v = raw[o + c];
          if (!v.isFinite) throw StateError('Invalid detection output');
          if (c < classes && v > raw[o + best]) best = c;
        }
        final score = math.sqrt(
          _sigmoid(raw[o + best]) * _sigmoid(raw[o + classes + 4]),
        );
        if (score < minScore) continue;
        final px = (gx + 0.5) * stride, py = (gy + 0.5) * stride;
        final s = size.toDouble();
        candidates.add(
          _Candidate(
            best,
            score,
            (px - raw[o + classes]).clamp(0.0, s),
            (py - raw[o + classes + 1]).clamp(0.0, s),
            (px + raw[o + classes + 2]).clamp(0.0, s),
            (py + raw[o + classes + 3]).clamp(0.0, s),
            math.exp(raw[o + classes + 5].clamp(_logMinM, _logMaxM)),
          ),
        );
      }
    }
  }
  candidates.sort((a, b) => b.score.compareTo(a.score));
  final kept = <_Candidate>[];
  for (final c in candidates.take(maxCandidates)) {
    if (kept.every((k) => k.iou(c) <= iouLimit)) kept.add(c);
  }

  final area = crop ?? const Rect.fromLTWH(0, 0, 1, 1);
  double u(double x) =>
      ((x - box.padX) / box.scale).clamp(0, box.width) / box.width;
  double v(double y) =>
      ((y - box.padY) / box.scale).clamp(0, box.height) / box.height;
  final distanceScale =
      box.resizedWidth /
      size /
      (contract.family.trainFocalPx / 1920) /
      area.width;
  return [
    for (final c in kept)
      if (u(c.x2) > u(c.x1) && v(c.y2) > v(c.y1))
        Detection(
          label: contract.family.label(c.cls),
          score: c.score,
          box: Rect.fromLTRB(
            area.left + u(c.x1) * area.width,
            area.top + v(c.y1) * area.height,
            area.left + u(c.x2) * area.width,
            area.top + v(c.y2) * area.height,
          ),
          modelDistanceM: c.distanceM * distanceScale,
        ),
  ];
}

class _Candidate {
  _Candidate(
    this.cls,
    this.score,
    this.x1,
    this.y1,
    this.x2,
    this.y2,
    this.distanceM,
  );
  final int cls;
  final double score, x1, y1, x2, y2, distanceM;

  double get area => math.max(0, x2 - x1) * math.max(0, y2 - y1);

  double iou(_Candidate o) {
    final w = math.min(x2, o.x2) - math.max(x1, o.x1);
    final h = math.min(y2, o.y2) - math.max(y1, o.y1);
    if (w <= 0 || h <= 0) return 0;
    final inter = w * h;
    return inter / math.max(area + o.area - inter, 1e-6);
  }
}
