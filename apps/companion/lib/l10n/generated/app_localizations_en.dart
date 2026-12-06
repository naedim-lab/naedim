// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Naedim';

  @override
  String get settings => 'Settings';

  @override
  String get overview => 'Overview';

  @override
  String get alerts => 'Alerts';

  @override
  String get alertRange => 'Alert range';

  @override
  String get padStrength => 'Pad strength';

  @override
  String get gentle => 'Gentle';

  @override
  String get medium => 'Medium';

  @override
  String get strong => 'Strong';

  @override
  String get stopStrength => 'Stop alerts always request full strength.';

  @override
  String get padRangeCamera => 'Pad range, camera';

  @override
  String get padRangeTof => 'Pad range, distance sensor';

  @override
  String get padRangeNote =>
      'Nearer hazards buzz the pad, farther ones are spoken. Stops and drop-offs buzz at any range.';

  @override
  String get phoneBackup => 'Vibrate the phone as a backup';

  @override
  String get voice => 'Voice';

  @override
  String get spokenAlerts => 'Spoken alerts';

  @override
  String get verbosity => 'How much to say';

  @override
  String get brief => 'Brief';

  @override
  String get standard => 'Standard';

  @override
  String get full => 'Full';

  @override
  String get briefNote => 'Only warnings and stops.';

  @override
  String get standardNote => 'Adds cautions and repeats lasting warnings.';

  @override
  String get fullNote => 'Repeats cautions and says what\'s approaching.';

  @override
  String get speakingSpeed => 'Speaking speed';

  @override
  String get slow => 'Slow';

  @override
  String get relaxed => 'Relaxed';

  @override
  String get normal => 'Normal';

  @override
  String get brisk => 'Brisk';

  @override
  String get fast => 'Fast';

  @override
  String get hearSample => 'Hear a sample';

  @override
  String get distanceUnit => 'Distances in';

  @override
  String get meters => 'Meters';

  @override
  String get feet => 'Feet';

  @override
  String get nameObjectsNote => 'Objects turned off still alert as obstacles.';

  @override
  String get emergency => 'Emergency';

  @override
  String get emergencySettingsNote =>
      'Who to contact after SOS or a dropped cane.';

  @override
  String get contactName => 'Contact name';

  @override
  String get contactPhone => 'Contact phone number';

  @override
  String get detectDrop => 'Detect a dropped cane';

  @override
  String get countdown => 'Countdown before calling';

  @override
  String get caneSetup => 'Cane setup';

  @override
  String get useDemo => 'Use the demo cane';

  @override
  String get appearance => 'Appearance';

  @override
  String get theme => 'Theme';

  @override
  String get auto => 'Auto';

  @override
  String get dark => 'Dark';

  @override
  String get light => 'Light';

  @override
  String get testsDemo => 'Tests and demo';

  @override
  String get yourCaneNote =>
      'Use the Wi-Fi name and password set on your camera unit.';

  @override
  String get cameraWifiName => 'Camera unit Wi-Fi name';

  @override
  String get cameraWifiPassword => 'Camera unit Wi-Fi password';

  @override
  String get setupCode => 'Setup code, if your cane came with one';

  @override
  String get notSaved => 'Not saved yet.';

  @override
  String get joinWifiNote =>
      'Android joins automatically. On iPhone, join in Wi-Fi settings.';

  @override
  String get saveWifi => 'Save camera Wi-Fi';

  @override
  String get sensorRememberFirst => 'Remembers the first nearby sensor unit.';

  @override
  String get sensorRemembered => 'Sensor saved. Other canes are ignored.';

  @override
  String get forgetSensor => 'Forget this sensor unit';

  @override
  String get forgetSensorHint =>
      'The next sensor unit found nearby takes its place';

  @override
  String get pauseGuidance => 'Pause guidance';

  @override
  String get startGuidance => 'Start guidance';

  @override
  String get aroundMe => 'Around me';

  @override
  String get aroundMeHint => 'Speaks everything the cane can detect';

  @override
  String get sos => 'SOS';

  @override
  String get sosHint => 'Counts down 5 seconds, then calls for help';

  @override
  String get caneConnected => 'Cane connected';

  @override
  String get sensorOnly => 'Sensor unit only';

  @override
  String get cameraOnly => 'Camera unit only';

  @override
  String get connectingCane => 'Connecting to cane';

  @override
  String get caneDisconnected => 'Cane not connected';

  @override
  String get demo => 'Demo';

  @override
  String get paused => 'Guidance is paused';

  @override
  String get pausedSpoken => 'Guidance is paused.';

  @override
  String get pausedNote => 'The cane does not vibrate on its own.';

  @override
  String get offlineSpoken =>
      'Cane not connected. No warnings are coming from the phone.';

  @override
  String get offlineNote => 'No alerts. Check that both units are on.';

  @override
  String get clearSensorSpoken => 'Path clear. Objects will not be named.';

  @override
  String get clearSpoken => 'Path clear.';

  @override
  String get clear => 'Path clear';

  @override
  String get cameraOnlyNote =>
      'Camera only. Distances are rough, and drop-offs aren\'t detected.';

  @override
  String get stop => 'Stop';

  @override
  String get aboutPrefix => 'About ';

  @override
  String get activity => 'Activity';

  @override
  String get show => 'Show';

  @override
  String get all => 'All';

  @override
  String get cane => 'Cane';

  @override
  String get emptyActivity => 'Alerts show up here with time and distance.';

  @override
  String get urgent => 'Urgent';

  @override
  String get warning => 'Warning';

  @override
  String get caution => 'Caution';

  @override
  String get noted => 'Noted';

  @override
  String get emergencyContact => 'your emergency contact';

  @override
  String get caneDroppedQuestion => 'The cane was dropped.\nAre you okay?';

  @override
  String get callingHelp => 'Calling for help';

  @override
  String get noContactCountdown => 'No contact set. Calling out for help in';

  @override
  String get imOkay => 'I\'m okay';

  @override
  String get cancelHelpHint => 'Cancels the call for help';

  @override
  String get helpRequested => 'Help requested';

  @override
  String get noContactActive =>
      'No contact is set. Calling out to people nearby.';

  @override
  String get endEmergency => 'End emergency';

  @override
  String get emergencyEnded => 'Emergency ended.';

  @override
  String get welcomeTitle => 'A cane that sees further';

  @override
  String get welcomeOverhead => 'Warns of obstacles at head height';

  @override
  String get welcomeObstacles => 'Alerts you to nearby obstacles';

  @override
  String get welcomeSweep => 'Sweep wide to scan farther';

  @override
  String get continueAction => 'Continue';

  @override
  String get padIntro => 'How the pad feels';

  @override
  String get padIntroNote =>
      'The buzzing side shows where. Faster means closer. All three means stop.';

  @override
  String get connectCane => 'Connect your cane';

  @override
  String get connectIntro =>
      'Turn both units on nearby. The app connects automatically.';

  @override
  String get noBluetooth =>
      'This phone has no Bluetooth, so it can\'t connect to a cane.';

  @override
  String get demoCane => 'Demo cane';

  @override
  String get tryWithoutCane => 'No cane yet? Try without one';

  @override
  String get contactTitle => 'Emergency contact';

  @override
  String get contactIntro =>
      'Contacted after SOS or a dropped cane.\nYou can also add one later in Settings.';

  @override
  String get finish => 'Finish';

  @override
  String get skipSetup => 'Skip setup';

  @override
  String get back => 'Back';

  @override
  String get testPad => 'Test the pad';

  @override
  String get whatCaneSees => 'What the cane sees';

  @override
  String get distanceSensor => 'Distance sensor';

  @override
  String get ground => 'Ground';

  @override
  String get obstacle => 'Obstacle';

  @override
  String get overhead => 'Overhead';

  @override
  String get drop => 'Drop';

  @override
  String get noReading => 'No reading';

  @override
  String get camera => 'Camera';

  @override
  String get noPicture => 'No picture';

  @override
  String get simulatedCamera => 'Simulated camera';

  @override
  String get street => 'Street';

  @override
  String get sensorPower => 'Sensor unit power';

  @override
  String get sensorPowerNote => 'Turn off for camera-only mode.';

  @override
  String get cameraPower => 'Camera unit power';

  @override
  String get cameraPowerNote => 'Turn off for sensor-only mode.';

  @override
  String get brightSun => 'Bright sunlight';

  @override
  String get brightSunNote => 'Cuts the distance sensor\'s range to about 1 m.';

  @override
  String get pickUp => 'Pick the cane up';

  @override
  String get dropCane => 'Drop the cane';

  @override
  String get dropHint =>
      'After 8 seconds on the ground, starts the fall countdown';

  @override
  String get sensorOnlySummary =>
      'Sensor only. Distances and drop-offs work, but objects aren\'t named and the pad is off.';

  @override
  String get cameraOnlySummary =>
      'Camera only. Distances are rough, and drop-offs aren\'t detected.';

  @override
  String get offlineSummary =>
      'Guidance off. The cane does not vibrate on its own.';

  @override
  String get visionFailed =>
      'Object recognition failed. Camera alerts are off.';

  @override
  String get visionSlow =>
      'Object recognition is too slow. Camera alerts are off.';

  @override
  String get padFailedWarning =>
      'Pad not responding. Alerts use the phone instead.';

  @override
  String get padFaultWarning =>
      'The pad has a motor fault. Alerts use the phone for now.';

  @override
  String get connected => 'Connected';

  @override
  String get connectedNoData => 'Connected, no data';

  @override
  String get connecting => 'Connecting';

  @override
  String get disconnected => 'Not connected';

  @override
  String get connect => 'Connect';

  @override
  String get caneBattery => 'Cane battery';

  @override
  String get unavailable => 'Unavailable';

  @override
  String get charging => 'Charging';

  @override
  String get lowBattery => 'Low battery';

  @override
  String get padNoAnswer =>
      'The pad didn\'t answer. Check the cane connection.';

  @override
  String get left => 'Left';

  @override
  String get middle => 'Middle';

  @override
  String get right => 'Right';

  @override
  String get allPadHint =>
      'Taps all three motors to demonstrate the stop warning';

  @override
  String get language => 'Language';

  @override
  String get languageNote => 'Used for the app and spoken alerts.';

  @override
  String get guidanceStarted => 'Guidance started';

  @override
  String get guidancePaused => 'Guidance paused';

  @override
  String get guidanceOn => 'Guidance on.';

  @override
  String get guidanceOnStarting =>
      'Guidance on. Object recognition is starting.';

  @override
  String get guidanceOnVisionFailed =>
      'Guidance on. Object recognition is not working.';

  @override
  String get guidanceOnNoCamera => 'Guidance on. Camera unit is not connected.';

  @override
  String get guidanceOnNoSensor => 'Guidance on. Sensor unit is not connected.';

  @override
  String get guidanceOnStartingNoSensor =>
      'Guidance on. Object recognition is starting. The sensor unit is not connected.';

  @override
  String get guidanceOnFailedNoSensor =>
      'Guidance on, but object recognition is not working and the sensor unit is not connected.';

  @override
  String get guidanceOnOffline => 'Guidance on, but the cane is not connected.';

  @override
  String get guidancePausedSpoken => 'Guidance paused.';

  @override
  String get visionFailedNoSensor =>
      'Object recognition is not working and the sensor unit is not connected.';

  @override
  String get caneNotConnectedSpoken => 'The cane is not connected.';

  @override
  String get sceneCameraOnly =>
      'Nothing recognized by the camera, which cannot tell whether the path is clear.';

  @override
  String get sceneNothingNear =>
      'Nothing detected close ahead. The distance sensor does not check for drop-offs.';

  @override
  String get nothingDetected => 'Nothing detected';

  @override
  String get nothingInView => 'nothing in view';

  @override
  String get sceneClear => 'Nothing detected. Path looks clear.';

  @override
  String get visionNotWorking => 'Object recognition is not working.';

  @override
  String get cameraNotConnected => 'Camera unit is not connected.';

  @override
  String get sensorNotConnected => 'Sensor unit is not connected.';

  @override
  String get forHelp => 'for help';

  @override
  String get fallQuestionSpoken => 'The cane was dropped. Are you okay? ';

  @override
  String get possibleFall => 'Possible fall detected';

  @override
  String get cancelled => 'Cancelled.';

  @override
  String get emergencyCancelled => 'Emergency cancelled';

  @override
  String get recognitionBack => 'Object recognition is back.';

  @override
  String get cameraBack => 'Camera unit is back.';

  @override
  String get bothConnected => 'Both units connected';

  @override
  String get recognitionReady => 'Object recognition is ready.';

  @override
  String get sensorBack => 'Sensor unit is back.';

  @override
  String get caneConnectedSpoken => 'Cane connected.';

  @override
  String get sensorConnected => 'Sensor unit connected';

  @override
  String get recognitionStopped => 'Object recognition stopped';

  @override
  String get cameraLost => 'Camera unit lost';

  @override
  String get sensorConnectedVisionFailed =>
      'Sensor unit connected. Object recognition is not working.';

  @override
  String get sensorConnectedCameraOffline =>
      'Sensor unit connected. Camera unit is still offline.';

  @override
  String get recognitionStoppedSensorWorks =>
      'Object recognition stopped. Distance sensing still works.';

  @override
  String get cameraLostSensorWorks =>
      'Camera unit lost. Distance sensing still works.';

  @override
  String get cameraConnected => 'Camera unit connected';

  @override
  String get sensorLost => 'Sensor unit lost';

  @override
  String get recognitionReadySensorOffline =>
      'Object recognition is ready. Sensor unit is still offline.';

  @override
  String get cameraConnectedSensorOffline =>
      'Camera unit connected. Sensor unit is still offline.';

  @override
  String get sensorLostCameraOnly =>
      'Sensor unit lost. Camera only. Drop-offs and falls will not be detected.';

  @override
  String get recognitionStoppedNoWarnings =>
      'Object recognition stopped. No warnings from the phone.';

  @override
  String get caneDisconnectedEvent => 'Cane disconnected';

  @override
  String get caneDisconnectedNoWarnings =>
      'Cane disconnected. No warnings from the phone.';

  @override
  String get noPad => 'No pad can be reached';

  @override
  String get noPadSensorOnlyEvent => 'No pad: camera unit not connected';

  @override
  String get phoneVibratesInstead => 'The phone vibrates instead';

  @override
  String get warningsSpokenOnly => 'Warnings are spoken only';

  @override
  String get noPadSensorOnly =>
      'The cane pad is off. It needs the camera unit, which is not connected. Warnings are spoken only.';

  @override
  String get noPadSensorOnlyPhone =>
      'The cane pad is off. It needs the camera unit, which is not connected. The phone will vibrate instead.';

  @override
  String get helpNeeded => 'Help needed.';

  @override
  String get noContactHelp => 'No emergency contact is set. Help needed.';

  @override
  String get fallReason => 'A possible fall was detected.';

  @override
  String get manualReason => 'Help was requested from the app.';

  @override
  String get contactNotified => 'Emergency contact notified';

  @override
  String get noContact => 'No emergency contact set';

  @override
  String get contactFailed => 'Could not reach emergency contact';

  @override
  String get padMotorFaultPhone =>
      'The cane pad has a motor fault. The phone will vibrate instead.';

  @override
  String get padMotorFault => 'The cane pad has a motor fault.';

  @override
  String get padNoResponsePhone =>
      'The cane pad is not responding. The phone will vibrate instead.';

  @override
  String get padNoResponse => 'The cane pad is not responding.';

  @override
  String get fieldInactive => 'Field view. Not active.';

  @override
  String get noData => 'no data';

  @override
  String get onlyGround => 'only ground in view';

  @override
  String get recognitionStarting => 'starting recognition';

  @override
  String get recognitionTooSlow => 'pictures cannot be recognised in time';

  @override
  String get nothingRecognised => 'nothing recognised';

  @override
  String get city => 'City';

  @override
  String get quiet => 'Quiet';

  @override
  String get crossing => 'Crossing';

  @override
  String get cityDescription =>
      'Pole, people, low branch, cyclist, parked cars, stairs down.';

  @override
  String get quietDescription => 'Clear path to verify the cane stays quiet.';

  @override
  String get crossingDescription =>
      'Passing cars, a bus, and crossing pedestrians.';

  @override
  String get obstacles => 'Obstacles';

  @override
  String get overheadObstacles => 'Overhead obstacles';

  @override
  String get dropOffs => 'Drop-offs';

  @override
  String get people => 'People';

  @override
  String get vehicles => 'Cars, buses and trucks';

  @override
  String get cycles => 'Bicycles and motorcycles';

  @override
  String get animals => 'Animals';

  @override
  String get seating => 'Benches and chairs';

  @override
  String get fixtures => 'Hydrants, signs and planters';

  @override
  String get zoneLeft => 'on your left';

  @override
  String get zoneCenter => 'ahead';

  @override
  String get zoneRight => 'on your right';

  @override
  String get ahead => 'Ahead';

  @override
  String get veryClose => 'very close';

  @override
  String get sensorUnit => 'Sensor unit';

  @override
  String get cameraUnit => 'Camera unit';

  @override
  String watching(String range) {
    return 'Watching $range ahead.';
  }

  @override
  String watchingUnnamed(String range) {
    return 'Watching $range ahead, without naming objects.';
  }

  @override
  String opensOverview(String status) {
    return '$status. Opens overview.';
  }

  @override
  String stepPosition(int index, int total) {
    return 'Step $index of $total';
  }

  @override
  String seconds(int count) {
    return '$count s';
  }

  @override
  String secondsSpoken(int count) {
    return '$count seconds';
  }

  @override
  String contactingIn(String name) {
    return 'Contacting $name in';
  }

  @override
  String reachingContact(String name) {
    return 'Reaching $name…';
  }

  @override
  String messageReady(String name) {
    return 'Location message ready for $name. Calling out nearby.';
  }

  @override
  String couldNotReach(String name) {
    return 'Couldn\'t reach $name. Calling out nearby.';
  }

  @override
  String decrease(String label) {
    return 'Decrease $label';
  }

  @override
  String increase(String label) {
    return 'Increase $label';
  }

  @override
  String tapMotor(String label) {
    return 'Taps the $label motor once';
  }

  @override
  String connectUnit(String name) {
    return 'Connect $name';
  }

  @override
  String countdownStarted(int count) {
    return 'Countdown started, $count seconds';
  }

  @override
  String emergencyCountdownSpoken(String lead, String name, int count) {
    return '${lead}Calling $name in $count seconds. Press I am okay to cancel.';
  }

  @override
  String contactingNow(String name) {
    return 'Contacting $name now.';
  }

  @override
  String estimatedDistance(String distance) {
    return 'About $distance';
  }

  @override
  String padDriverFault(String name) {
    return '$name pad driver reports a fault';
  }

  @override
  String padDriverRecovered(String name) {
    return '$name pad driver fault cleared';
  }

  @override
  String padResponding(String name) {
    return '$name pad is responding again';
  }

  @override
  String padBack(String name) {
    return '$name pad is back.';
  }

  @override
  String padNotResponding(String name) {
    return '$name pad is not responding';
  }

  @override
  String unitBatteryLow(String name, int percent) {
    return '$name battery low, $percent%.';
  }

  @override
  String fieldClear(String zone) {
    return '$zone clear.';
  }

  @override
  String fieldHazard(String zone, String name, String distance) {
    return '$zone: $name, $distance.';
  }

  @override
  String fieldDescription(String description) {
    return 'Field view. $description';
  }

  @override
  String sensorDescription(String sensor, String camera) {
    return 'Distance sensor: $sensor. Camera: $camera.';
  }

  @override
  String sensorZones(int obstacles, int drops) {
    return '$obstacles zones show an obstacle, $drops show a drop';
  }

  @override
  String get sampleAlert => 'Person ahead.';

  @override
  String get person => 'person';

  @override
  String get bicycle => 'bicycle';

  @override
  String get motorcycle => 'motorcycle';

  @override
  String get car => 'car';

  @override
  String get bus => 'bus';

  @override
  String get truck => 'truck';

  @override
  String get dog => 'dog';

  @override
  String get cat => 'cat';

  @override
  String get bench => 'bench';

  @override
  String get chair => 'chair';

  @override
  String get couch => 'couch';

  @override
  String get fireHydrant => 'fire hydrant';

  @override
  String get parkingMeter => 'parking meter';

  @override
  String get pottedPlant => 'potted plant';

  @override
  String get obstacleNoun => 'obstacle';

  @override
  String get overheadNoun => 'overhead obstacle';

  @override
  String get dropOffNoun => 'drop-off';

  @override
  String get pole => 'pole';

  @override
  String get branch => 'branch';

  @override
  String get barricade => 'barricade';

  @override
  String get bollard => 'bollard';

  @override
  String get cart => 'cart';

  @override
  String get kiosk => 'kiosk';

  @override
  String get signBoard => 'sign board';

  @override
  String get utilityBox => 'utility box';

  @override
  String get scooter => 'scooter';

  @override
  String get busStop => 'bus stop';

  @override
  String get stroller => 'stroller';

  @override
  String get table => 'table';

  @override
  String get trafficLight => 'traffic light';

  @override
  String get signalBox => 'signal box';

  @override
  String get trafficSign => 'traffic sign';

  @override
  String get tree => 'tree';

  @override
  String get wheelchair => 'wheelchair';

  @override
  String get shelf => 'shelf';

  @override
  String get trashBin => 'trash bin';

  @override
  String get bag => 'bag';

  @override
  String get box => 'box';

  @override
  String get door => 'door';

  @override
  String get printer => 'printer';

  @override
  String get bed => 'bed';

  @override
  String get whiteboard => 'whiteboard';

  @override
  String get oneMeter => '1 meter';

  @override
  String get approaching => ', approaching';

  @override
  String metersSpoken(String value) {
    return '$value meters';
  }

  @override
  String feetSpoken(int value) {
    return '$value feet';
  }

  @override
  String hazardHeadline(String name, String zone) {
    return '$name $zone';
  }

  @override
  String stopSpoken(String headline) {
    return 'Stop. $headline.';
  }

  @override
  String hazardSpoken(String headline, String approaching) {
    return '$headline$approaching.';
  }

  @override
  String hazardBrief(String headline) {
    return '$headline.';
  }

  @override
  String get danger => 'Danger';

  @override
  String get pickedUpCancelled => 'Cane picked up. Cancelled.';

  @override
  String get languageKorean => '한국어';

  @override
  String get languageEnglish => 'English';

  @override
  String get wordmark => 'Naedim';

  @override
  String get connectionProblem =>
      'Connection problem. Check power and Settings.';

  @override
  String get pairingBoth => 'Enter camera Wi-Fi name and password.';

  @override
  String get pairingName => 'Enter camera Wi-Fi name.';

  @override
  String get pairingNameLong => 'That Wi-Fi name is too long.';

  @override
  String get pairingPasswordCharacters =>
      'Password allows English letters, digits, spaces, and symbols only.';

  @override
  String get pairingPasswordLength => 'Password must be 12–63 characters.';

  @override
  String get bluetoothPermission =>
      'Allow Bluetooth permission in system settings.';

  @override
  String get bluetoothOff => 'Turn on Bluetooth to connect.';

  @override
  String get bluetoothUnsupported => 'This phone has no Bluetooth LE.';

  @override
  String get bluetoothNotReady => 'Bluetooth is not ready yet.';

  @override
  String get bluetoothRetry => 'Bluetooth error. Trying again.';

  @override
  String get sensorNotFound => 'Sensor unit not found. Check power and range.';

  @override
  String get boundSensorNotFound =>
      'Saved sensor not found. Check power, or forget it in Settings.';

  @override
  String get linkDisconnected => 'Disconnected.';

  @override
  String get sensorVersionMissing =>
      'Sensor firmware unknown. Restart it or update cane and app.';

  @override
  String get sensorVersionMismatch =>
      'Sensor firmware mismatch. Update cane and app together.';

  @override
  String get cameraVersionMissing =>
      'Camera firmware unknown. Restart it or update cane and app.';

  @override
  String get cameraNotAnswering =>
      'The camera isn\'t answering. Check its power.';

  @override
  String get cameraNotReachable => 'Camera unreachable. Check power and Wi-Fi.';

  @override
  String get cameraRetry => 'Camera connection error. Trying again.';

  @override
  String get cameraVersionMismatch =>
      'Camera firmware mismatch. Update cane and app together.';

  @override
  String get cameraNotSetup =>
      'The camera isn\'t set up. Enter its Wi-Fi in Settings.';

  @override
  String get cameraWifiNotFound =>
      'Camera Wi-Fi not found. Check power and Settings.';

  @override
  String get cameraWifiFailed => 'Could not join the camera unit Wi-Fi.';

  @override
  String get serviceTitle => 'Naedim is active';

  @override
  String get serviceText =>
      'Guiding you, or handling an emergency. Tap to open.';

  @override
  String get serviceChannel => 'Guidance';

  @override
  String get serviceChannelDescription => 'Shown while the app is guiding.';

  @override
  String get locationUnavailable => 'My location could not be determined.';

  @override
  String automaticMessage(String reason, String location) {
    return 'This is an automatic message from Naedim. $reason $location';
  }

  @override
  String currentLocation(String link) {
    return 'I am here: $link';
  }

  @override
  String lastLocation(String age, String link) {
    return 'My last known position, $age ago: $link';
  }

  @override
  String minutes(int count) {
    return '$count minutes';
  }

  @override
  String hours(int count) {
    return '$count hours';
  }

  @override
  String get lookingAhead => 'Looking ahead.';

  @override
  String get lookAheadNothing => 'Nothing recognized further ahead.';

  @override
  String get lookAheadGroundLevel => 'Nearby ground looks level.';

  @override
  String get lookAheadGroundUnknown => 'Nearby ground is not being checked.';

  @override
  String get lookAheadNoCamera =>
      'The camera is not working, so nothing further ahead was checked.';

  @override
  String get lookAheadCaveat =>
      'The camera cannot detect curbs, steps or poles.';

  @override
  String get lookAheadEvent => 'Looked ahead';

  @override
  String get lookAheadSetting => 'Look ahead when I sweep wide';

  @override
  String get lookAheadNote => 'Hear what\'s further ahead.';

  @override
  String get sweepCalibration => 'Sweep calibration';

  @override
  String get sweepCalibrationNote =>
      'Learns your usual and wide sweeps. Do this somewhere safe.';

  @override
  String get startCalibration => 'Start calibration';

  @override
  String get forgetCalibration => 'Forget calibration';

  @override
  String get calibrationNone => 'Learns your sweep automatically as you walk.';

  @override
  String calibrationSaved(int usual, int wide) {
    return 'Usual sweep $usual°, wide sweep $wide°.';
  }

  @override
  String calibrationUsualStatus(int count) {
    return 'Sweep the way you normally do. $count more strokes.';
  }

  @override
  String calibrationWideStatus(int count) {
    return 'Now sweep wider, as if unsure. $count more strokes.';
  }

  @override
  String get calibrationUsualSpoken =>
      'Sweep the cane the way you normally do while walking.';

  @override
  String get calibrationWideSpoken =>
      'Now sweep wider, the way you would when unsure what is ahead.';

  @override
  String calibrationDoneSpoken(int usual, int wide) {
    return 'Calibration saved. Usual sweep $usual degrees, wide sweep $wide degrees.';
  }

  @override
  String get calibrationTooFewSpoken =>
      'Calibration stopped. No regular sweeps were found. Check that the sensor unit is connected, then try again.';

  @override
  String get calibrationNotWiderSpoken =>
      'Calibration stopped. The wide sweeps were too close to your usual ones. Try again with bigger sweeps.';

  @override
  String get calibrationCancelledSpoken => 'Calibration cancelled.';

  @override
  String get calibrationNeedsSensor => 'Connect the sensor unit to calibrate.';

  @override
  String get caneMotion => 'Cane motion';

  @override
  String get motionUnknown => 'Motion unknown';

  @override
  String get motionStationary => 'Stationary';

  @override
  String get motionMoving => 'Moving';

  @override
  String get motionSweeping => 'Sweeping';

  @override
  String get motionWideSweeping => 'Wide sweep';

  @override
  String get motionLookingAhead => 'Looking ahead';

  @override
  String get sweepWidth => 'Sweep width';

  @override
  String get sweepBaseline => 'Baseline';

  @override
  String get sweepWideThreshold => 'Wide threshold';

  @override
  String get sweepHeading => 'Heading';

  @override
  String get sweepGyro => 'Gyro';

  @override
  String get sweepOffset => 'Sweep offset';

  @override
  String get sweepLastStroke => 'Last stroke';

  @override
  String get strokeValid => 'valid';

  @override
  String get strokeInvalid => 'invalid';

  @override
  String get imuSamples => 'IMU samples';

  @override
  String get imuGaps => 'IMU gaps';

  @override
  String get sweepWide => 'Sweep wide';

  @override
  String get sweepWideNote => 'Simulates a wide sweep to trigger Look ahead.';

  @override
  String get testBed => 'Phone test bed';

  @override
  String get testBedNote =>
      'Changes here pause guidance. Tap Start to resume. Thresholds stay provisional until measured on hardware.';

  @override
  String get inferenceTime => 'Last inference';

  @override
  String get inferenceError => 'Inference error';

  @override
  String get runBenchmark => 'Benchmark selected model';

  @override
  String get benchmarkRunning => 'Benchmark running…';

  @override
  String get copyReport => 'Copy benchmark report';

  @override
  String get cameraSource => 'Camera source';

  @override
  String get espCamera => 'ESP32-CAM';

  @override
  String get phoneCamera => 'Phone camera';

  @override
  String get phoneCameraError =>
      'Camera error. Retry by selecting the camera source again.';

  @override
  String get lookAheadAction => 'Look ahead';

  @override
  String get lookAheadManualNote =>
      'Hold the cane straight ahead. Left and right are relative to the camera.';

  @override
  String get lookAheadUnavailable =>
      'Look ahead needs guidance, Standard or Full voice, and Look ahead turned on. Wait 8 seconds between tries.';

  @override
  String get lookAheadDetailUnavailable =>
      'The detail picture was unavailable. Nothing further ahead was checked.';

  @override
  String get lookAheadUnavailableEvent => 'Look-ahead unavailable';

  @override
  String fieldUnknown(String zone) {
    return '$zone: no obstacle recognized; ground unchecked.';
  }

  @override
  String get notSet => 'Not set';

  @override
  String get voiceOff => 'Spoken alerts off';

  @override
  String get nameObjectsShort => 'Named objects';

  @override
  String namedCount(int on, int total) {
    return '$on of $total';
  }

  @override
  String get settingsGroupGuidance => 'Guidance';

  @override
  String get settingsGroupSafety => 'Safety and cane';

  @override
  String fallCountdown(String time) {
    return 'Fall $time';
  }

  @override
  String get fieldAllStop =>
      'Stop vibration requested on all three pad motors.';

  @override
  String get groundUncheckedNote => 'Ground unchecked.';
}
