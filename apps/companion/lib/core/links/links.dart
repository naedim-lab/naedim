import 'package:flutter/foundation.dart';

import '../perception/detection.dart';
import '../protocol/haptic_command.dart';
import '../protocol/imu_sample.dart';
import '../protocol/tof_frame.dart';
import '../protocol/unit_status.dart';

enum LinkState { disconnected, connecting, connected }

abstract class UnitLink {
  String get displayName;

  ValueListenable<LinkState> get state;

  ValueListenable<UnitStatus?> get status;

  ValueListenable<String?> get error;

  Future<void> connect();
  Future<void> disconnect();

  void dispose();
}

abstract class SensorLink extends UnitLink {
  Stream<TofFrame> get tofFrames;
  Stream<ImuSample> get imuSamples;
}

abstract class CameraLink extends UnitLink {
  Stream<CameraFrame> get frames;

  Future<bool> sendHaptics(HapticCommand command);

  Stream<HapticAck> get hapticAcks;

  Future<bool> requestDetail(int id);

  Stream<DetailFrame> get details;
}
