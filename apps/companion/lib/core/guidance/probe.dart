import '../perception/motion.dart';
import '../protocol/imu_sample.dart';
import 'engine.dart';

abstract interface class GuidanceProbe {
  void imu(GuidanceEngine engine, ImuSample sample, Duration at);

  void motionChanged(
    GuidanceEngine engine,
    MotionState from,
    MotionState to,
    Duration at,
  );

  void stroke(SweepStroke stroke, Duration at);

  void calibration(SweepCalibrator? calibrator, Duration at);

  void lookAheadStarted(Duration at);

  void lookAheadFinished(String text, Duration at, {required bool checked});

  void stepped(GuidanceEngine engine, Duration at);
}
