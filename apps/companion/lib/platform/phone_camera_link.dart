import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:image/image.dart' as img;

import '../core/links/links.dart';
import '../core/perception/detection.dart';
import '../core/protocol/haptic_command.dart';
import '../core/protocol/unit_status.dart';

class PhoneCameraLink with WidgetsBindingObserver implements CameraLink {
  PhoneCameraLink([this.longestSide = 320]) {
    WidgetsBinding.instance.addObserver(this);
  }
  final int longestSide;

  @override
  String get displayName => 'Phone camera';
  final _state = ValueNotifier(LinkState.disconnected);
  final _status = ValueNotifier<UnitStatus?>(null);
  final _error = ValueNotifier<String?>(null);
  @override
  ValueListenable<LinkState> get state => _state;
  @override
  ValueListenable<UnitStatus?> get status => _status;
  @override
  ValueListenable<String?> get error => _error;
  final _frames = StreamController<CameraFrame>.broadcast();
  @override
  Stream<CameraFrame> get frames => _frames.stream;
  @override
  Stream<DetailFrame> get details => const Stream.empty();

  CameraController? _camera;
  Timer? _timer;
  // CameraX has one process-wide session. Finish closing the old link before opening its replacement.
  static Future<void> _deviceWork = Future.value();
  bool _wanted = false;
  bool _foreground = true;
  bool _disposed = false;
  bool _capturing = false;
  int _generation = 0;
  int _sequence = 0;

  bool _current(int generation) =>
      !_disposed && _wanted && _foreground && generation == _generation;

  @override
  Future<void> connect() {
    if (_disposed) return Future.value();
    _wanted = true;
    return _restart();
  }

  Future<void> _restart() {
    final generation = ++_generation;
    _timer?.cancel();
    _timer = null;
    if (!_disposed) _state.value = LinkState.disconnected;
    _deviceWork = _deviceWork.then((_) async {
      await _closeCamera();
      if (!_current(generation)) return;
      _state.value = LinkState.connecting;
      _error.value = null;
      try {
        final cameras = await availableCameras();
        final rear = cameras
            .where((c) => c.lensDirection == CameraLensDirection.back)
            .firstOrNull;
        if (rear == null) {
          throw CameraException('NoRearCamera', 'Rear camera unavailable');
        }
        final camera = _camera = CameraController(
          rear,
          longestSide > 320 ? ResolutionPreset.medium : ResolutionPreset.low,
          enableAudio: false,
        );
        await camera.initialize();
        if (!_current(generation)) return;
        await camera.setFlashMode(FlashMode.off);
        await camera.lockCaptureOrientation(DeviceOrientation.portraitUp);
        if (!_current(generation)) return;
        _state.value = LinkState.connected;
        _timer = Timer.periodic(
          const Duration(milliseconds: 250),
          (_) => _capture(generation),
        );
        _capture(generation);
      } catch (e) {
        await _closeCamera();
        if (_current(generation)) {
          _error.value = e.toString();
          _state.value = LinkState.disconnected;
        }
      }
    });
    return _deviceWork;
  }

  void _capture(int generation) {
    if (_capturing || !_current(generation)) return;
    _capturing = true;
    _deviceWork = _deviceWork
        .then((_) async {
          if (!_current(generation)) return;
          final camera = _camera;
          if (camera == null) return;
          XFile? picture;
          try {
            final age = Stopwatch()..start();
            picture = await camera.takePicture().timeout(
              const Duration(seconds: 10),
            );
            final jpeg = await preparePhoneJpeg(
              await picture.readAsBytes(),
              longestSide: longestSide,
            );
            if (!_current(generation)) return;
            if (_sequence == 0 && !kReleaseMode) {
              debugPrint(
                'PHONE_CAMERA first_frame_bytes=${jpeg.length} age_ms=${age.elapsedMilliseconds}',
              );
            }
            _frames.add(
              CameraFrame(
                seq: _sequence++ & 0xffff,
                jpeg: jpeg,
                ageMs: age.elapsedMilliseconds,
              ),
            );
            _error.value = null;
          } catch (e) {
            if (_current(generation)) {
              _error.value = e.toString();
              _state.value = LinkState.disconnected;
              _timer?.cancel();
              await _closeCamera();
            }
          } finally {
            if (picture != null) {
              try {
                await File(picture.path).delete();
              } on FileSystemException {
                // The camera plugin can delete the temporary file first.
              }
            }
          }
        })
        .whenComplete(() {
          _capturing = false;
        });
  }

  Future<void> _closeCamera() async {
    final camera = _camera;
    _camera = null;
    try {
      await camera?.dispose();
    } catch (e) {
      if (!_disposed) _error.value = e.toString();
    }
  }

  @override
  Future<void> disconnect() {
    _wanted = false;
    return _restart();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (_foreground == foreground) return;
    _foreground = foreground;
    unawaited(_restart());
  }

  @override
  Future<bool> requestDetail(int id) async => false;

  @override
  Future<bool> sendHaptics(HapticCommand command) async => false;

  @override
  Stream<HapticAck> get hapticAcks => const Stream.empty();

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _wanted = false;
    ++_generation;
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(
      _deviceWork = _deviceWork.whenComplete(() async {
        await _closeCamera();
        await _frames.close();
        _state.dispose();
        _status.dispose();
        _error.dispose();
      }),
    );
  }
}

Future<Uint8List> preparePhoneJpeg(
  Uint8List jpeg, {
  int longestSide = 320,
}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(jpeg);
  ui.ImageDescriptor? descriptor;
  ui.Codec? codec;
  ui.Image? frame;
  try {
    descriptor = await ui.ImageDescriptor.encoded(buffer);
    final longest = descriptor.width > descriptor.height
        ? descriptor.width
        : descriptor.height;
    final scale = longest > longestSide ? longestSide / longest : 1.0;
    codec = await descriptor.instantiateCodec(
      targetWidth: (descriptor.width * scale).round(),
      targetHeight: (descriptor.height * scale).round(),
    );
    frame = (await codec.getNextFrame()).image;
    final pixels = await frame.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (pixels == null) {
      throw const FormatException('Phone image pixels unavailable');
    }
    return await compute(_encodePhonePixels, (
      pixels.buffer.asUint8List(pixels.offsetInBytes, pixels.lengthInBytes),
      frame.width,
      frame.height,
    ));
  } finally {
    frame?.dispose();
    codec?.dispose();
    descriptor?.dispose();
    buffer.dispose();
  }
}

Uint8List _encodePhonePixels((Uint8List, int, int) job) {
  final (pixels, width, height) = job;
  final image = img.Image.fromBytes(
    width: width,
    height: height,
    bytes: pixels.buffer,
    bytesOffset: pixels.offsetInBytes,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
  return Uint8List.fromList(img.encodeJpg(image, quality: 85));
}
