import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

import '../core/perception/detection.dart';
import '../core/model/settings.dart';
import '../core/perception/detection_model.dart';

class _Worker {
  _Worker(this.interpreter, this.isolate, this.delegate, this.contract);
  final Interpreter interpreter;
  final IsolateInterpreter isolate;
  final XNNPackDelegate? delegate;

  final D0Contract contract;

  Future<void>? running;

  Future<void> close() async {
    await isolate.close();
    interpreter.close();
    delegate?.delete();
  }
}

/// A busy IsolateInterpreter can return without filling its output. Treat that as an error.
class TfliteDetector implements ObjectDetector {
  TfliteDetector({this.model = VisionModel.sidewalk});
  final VisionModel model;

  _Worker? _worker;

  _Worker? _abandoned;

  Future<_Worker>? _abandonedLoad;
  Future<_Worker>? _loading;
  bool _disposed = false;

  Future<_Worker> _load() async {
    final options = InterpreterOptions()..threads = 2;
    XNNPackDelegate? delegate;
    Interpreter? loaded;
    IsolateInterpreter? isolate;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        // The plugin's custom-options struct differs from the bundled Android library.
        delegate = XNNPackDelegate();
        options.addDelegate(delegate);
      }
      final interpreter = loaded = await Interpreter.fromAsset(
        'assets/models/${model.filename}',
        options: options,
      );
      DetectionTensor describe(Tensor t) =>
          DetectionTensor(t.name, t.shape, t.type.name);
      final inputs = interpreter.getInputTensors().map(describe).toList();
      final outputs = interpreter.getOutputTensors().map(describe).toList();
      final family = d0Family(model);
      await _checkMetadata(family);
      final contract = D0Contract(
        inputs,
        outputs,
        family: family,
        inputSize: model.inputSize,
      );
      isolate = await IsolateInterpreter.create(address: interpreter.address);
      return _Worker(interpreter, isolate, delegate, contract);
    } catch (_) {
      await isolate?.close();
      loaded?.close();
      delegate?.delete();
      rethrow;
    } finally {
      options.delete();
    }
  }

  static Future<void> _checkMetadata(D0Family family) async {
    final meta = jsonDecode(await rootBundle.loadString(family.metadataAsset));
    if (meta is! Map ||
        !listEquals(meta['class_names'] as List?, family.classNames) ||
        meta['train_camera_fx_fhd_px'] != family.trainFocalPx) {
      throw FormatException('${family.metadataAsset} does not match the app');
    }
  }

  Future<_Worker> _ready() {
    final current = _worker;
    if (current != null) return Future.value(current);
    return _loading ??= _startLoad();
  }

  Future<_Worker> _startLoad() {
    late final Future<_Worker> loading;
    loading = () async {
      try {
        final worker = await _load();
        if (_disposed || !identical(loading, _loading)) {
          await worker.close();
          throw StateError('Detector was reset while loading');
        }
        return _worker = worker;
      } finally {
        if (identical(loading, _loading)) _loading = null;
      }
    }();
    return loading;
  }

  @override
  Future<List<Detection>> detect(Uint8List jpeg, {Rect? crop}) async {
    if (_disposed) throw StateError('Detector is closed');
    final worker = await _ready();
    return _run(worker, jpeg, crop);
  }

  Future<List<Detection>> _run(
    _Worker worker,
    Uint8List jpeg,
    Rect? crop,
  ) async {
    final contract = worker.contract;
    if (_busy(worker)) throw StateError('Detector is still busy');
    final prepared = await compute(prepareD0, (
      jpeg,
      crop,
      contract.inputSize,
      contract.channelsLast,
    ));
    if (prepared == null) throw const FormatException('Undecodable picture');
    final (input, letterbox) = prepared;
    if (_disposed || !identical(worker, _worker)) {
      throw StateError('Detector was reset');
    }
    if (_busy(worker)) throw StateError('Detector is still busy');

    // decodeD0 rejects NaN so a skipped inference cannot appear to succeed.
    final output = Float32List(
      d0Points(contract.inputSize) * contract.rowLength,
    )..fillRange(0, 1, double.nan);
    // The plugin fills ByteBuffer output directly and leaves Uint8List output untouched.
    final run = worker.running = worker.isolate.runForMultipleInputs(
      [input.buffer],
      {0: output.buffer},
    );
    try {
      await run;
    } finally {
      if (identical(worker.running, run)) worker.running = null;
    }
    if (!identical(worker, _worker)) throw StateError('Detector was reset');
    return compute(_decode, (output, contract, letterbox, crop));
  }

  static bool _busy(_Worker worker) =>
      worker.running != null ||
      worker.isolate.state == IsolateInterpreterState.loading;

  bool get _abandonedSlotTaken => _abandoned != null || _abandonedLoad != null;

  @override
  Future<void> reset() async {
    final loading = _loading;
    if (loading != null) {
      if (_abandonedSlotTaken) {
        throw StateError('An earlier detector load is still stuck');
      }
      _loading = null;
      _abandonedLoad = loading;
      unawaited(
        loading.then<void>((_) {}, onError: (Object _) {}).whenComplete(() {
          if (identical(_abandonedLoad, loading)) _abandonedLoad = null;
        }),
      );
    }
    final worker = _worker;
    if (worker == null) return;
    final running = worker.running;
    if (running == null) {
      _worker = null;
      await worker.close();
      return;
    }
    if (_abandonedSlotTaken) {
      throw StateError('An earlier detector worker is still stuck');
    }
    _worker = null;
    _abandoned = worker;
    unawaited(
      running.then<void>((_) {}, onError: (Object _) {}).whenComplete(() async {
        if (identical(_abandoned, worker)) _abandoned = null;
        await worker.close();
      }),
    );
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    final loading = _loading;
    if (loading != null) {
      try {
        await loading;
      } catch (_) {}
    }
    final worker = _worker;
    _worker = null;
    if (worker == null) return;
    final running = worker.running;
    if (running == null) {
      await worker.close();
    } else {
      unawaited(
        running
            .then<void>((_) {}, onError: (Object _) {})
            .whenComplete(worker.close),
      );
    }
  }
}

List<Detection> _decode((Float32List, D0Contract, Letterbox, Rect?) job) {
  final (output, contract, letterbox, crop) = job;
  return decodeD0(output, contract, letterbox, crop: crop);
}

const _imagenetMean = [0.485, 0.456, 0.406];
const _imagenetStd = [0.229, 0.224, 0.225];

/// Input preprocessing matches training: centred grey (114) padding and ImageNet normalisation.
@visibleForTesting
(Float32List, Letterbox)? prepareD0((Uint8List, Rect?, int, bool) job) {
  final (jpeg, crop, size, channelsLast) = job;
  var decoded = img.decodeJpg(jpeg);
  if (decoded == null) return null;
  if (crop != null) {
    final x = (crop.left * decoded.width).round();
    final y = (crop.top * decoded.height).round();
    final w = (crop.width * decoded.width).round();
    final h = (crop.height * decoded.height).round();
    if (w < 8 || h < 8 || x < 0 || y < 0) return null;
    decoded = img.copyCrop(decoded, x: x, y: y, width: w, height: h);
  }
  final box = Letterbox(decoded.width, decoded.height, size);
  final resized = img.copyResize(
    decoded,
    width: box.resizedWidth,
    height: box.resizedHeight,
    interpolation: img.Interpolation.linear,
  );
  final rgb = resized.getBytes(order: img.ChannelOrder.rgb);
  final plane = size * size;
  final out = Float32List(plane * 3);
  for (var c = 0; c < 3; c++) {
    final pad = (114 / 255 - _imagenetMean[c]) / _imagenetStd[c];
    final lut = Float32List.fromList([
      for (var v = 0; v < 256; v++)
        (v / 255 - _imagenetMean[c]) / _imagenetStd[c],
    ]);
    for (var y = 0; y < size; y++) {
      final ry = y - box.padY;
      for (var x = 0; x < size; x++) {
        final rx = x - box.padX;
        final inside =
            rx >= 0 &&
            ry >= 0 &&
            rx < box.resizedWidth &&
            ry < box.resizedHeight;
        final value = inside
            ? lut[rgb[(ry * box.resizedWidth + rx) * 3 + c]]
            : pad;
        out[channelsLast ? (y * size + x) * 3 + c : c * plane + y * size + x] =
            value;
      }
    }
  }
  return (out, box);
}
