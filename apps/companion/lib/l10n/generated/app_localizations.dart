import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ko.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ko'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'Naedim'**
  String get appName;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @overview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get overview;

  /// No description provided for @alerts.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get alerts;

  /// No description provided for @alertRange.
  ///
  /// In en, this message translates to:
  /// **'Alert range'**
  String get alertRange;

  /// No description provided for @padStrength.
  ///
  /// In en, this message translates to:
  /// **'Pad strength'**
  String get padStrength;

  /// No description provided for @gentle.
  ///
  /// In en, this message translates to:
  /// **'Gentle'**
  String get gentle;

  /// No description provided for @medium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get medium;

  /// No description provided for @strong.
  ///
  /// In en, this message translates to:
  /// **'Strong'**
  String get strong;

  /// No description provided for @stopStrength.
  ///
  /// In en, this message translates to:
  /// **'Stop alerts always request full strength.'**
  String get stopStrength;

  /// No description provided for @padRangeCamera.
  ///
  /// In en, this message translates to:
  /// **'Pad range, camera'**
  String get padRangeCamera;

  /// No description provided for @padRangeTof.
  ///
  /// In en, this message translates to:
  /// **'Pad range, distance sensor'**
  String get padRangeTof;

  /// No description provided for @padRangeNote.
  ///
  /// In en, this message translates to:
  /// **'Nearer hazards buzz the pad, farther ones are spoken. Stops and drop-offs buzz at any range.'**
  String get padRangeNote;

  /// No description provided for @phoneBackup.
  ///
  /// In en, this message translates to:
  /// **'Vibrate the phone as a backup'**
  String get phoneBackup;

  /// No description provided for @voice.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get voice;

  /// No description provided for @spokenAlerts.
  ///
  /// In en, this message translates to:
  /// **'Spoken alerts'**
  String get spokenAlerts;

  /// No description provided for @verbosity.
  ///
  /// In en, this message translates to:
  /// **'How much to say'**
  String get verbosity;

  /// No description provided for @brief.
  ///
  /// In en, this message translates to:
  /// **'Brief'**
  String get brief;

  /// No description provided for @standard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get standard;

  /// No description provided for @full.
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get full;

  /// No description provided for @briefNote.
  ///
  /// In en, this message translates to:
  /// **'Only warnings and stops.'**
  String get briefNote;

  /// No description provided for @standardNote.
  ///
  /// In en, this message translates to:
  /// **'Adds cautions and repeats lasting warnings.'**
  String get standardNote;

  /// No description provided for @fullNote.
  ///
  /// In en, this message translates to:
  /// **'Repeats cautions and says what\'s approaching.'**
  String get fullNote;

  /// No description provided for @speakingSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speaking speed'**
  String get speakingSpeed;

  /// No description provided for @slow.
  ///
  /// In en, this message translates to:
  /// **'Slow'**
  String get slow;

  /// No description provided for @relaxed.
  ///
  /// In en, this message translates to:
  /// **'Relaxed'**
  String get relaxed;

  /// No description provided for @normal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get normal;

  /// No description provided for @brisk.
  ///
  /// In en, this message translates to:
  /// **'Brisk'**
  String get brisk;

  /// No description provided for @fast.
  ///
  /// In en, this message translates to:
  /// **'Fast'**
  String get fast;

  /// No description provided for @hearSample.
  ///
  /// In en, this message translates to:
  /// **'Hear a sample'**
  String get hearSample;

  /// No description provided for @distanceUnit.
  ///
  /// In en, this message translates to:
  /// **'Distances in'**
  String get distanceUnit;

  /// No description provided for @meters.
  ///
  /// In en, this message translates to:
  /// **'Meters'**
  String get meters;

  /// No description provided for @feet.
  ///
  /// In en, this message translates to:
  /// **'Feet'**
  String get feet;

  /// No description provided for @nameObjectsNote.
  ///
  /// In en, this message translates to:
  /// **'Objects turned off still alert as obstacles.'**
  String get nameObjectsNote;

  /// No description provided for @emergency.
  ///
  /// In en, this message translates to:
  /// **'Emergency'**
  String get emergency;

  /// No description provided for @emergencySettingsNote.
  ///
  /// In en, this message translates to:
  /// **'Who to contact after SOS or a dropped cane.'**
  String get emergencySettingsNote;

  /// No description provided for @contactName.
  ///
  /// In en, this message translates to:
  /// **'Contact name'**
  String get contactName;

  /// No description provided for @contactPhone.
  ///
  /// In en, this message translates to:
  /// **'Contact phone number'**
  String get contactPhone;

  /// No description provided for @detectDrop.
  ///
  /// In en, this message translates to:
  /// **'Detect a dropped cane'**
  String get detectDrop;

  /// No description provided for @countdown.
  ///
  /// In en, this message translates to:
  /// **'Countdown before calling'**
  String get countdown;

  /// No description provided for @caneSetup.
  ///
  /// In en, this message translates to:
  /// **'Cane setup'**
  String get caneSetup;

  /// No description provided for @useDemo.
  ///
  /// In en, this message translates to:
  /// **'Use the demo cane'**
  String get useDemo;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @auto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get auto;

  /// No description provided for @dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get dark;

  /// No description provided for @light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light;

  /// No description provided for @testsDemo.
  ///
  /// In en, this message translates to:
  /// **'Tests and demo'**
  String get testsDemo;

  /// No description provided for @yourCaneNote.
  ///
  /// In en, this message translates to:
  /// **'Use the Wi-Fi name and password set on your camera unit.'**
  String get yourCaneNote;

  /// No description provided for @cameraWifiName.
  ///
  /// In en, this message translates to:
  /// **'Camera unit Wi-Fi name'**
  String get cameraWifiName;

  /// No description provided for @cameraWifiPassword.
  ///
  /// In en, this message translates to:
  /// **'Camera unit Wi-Fi password'**
  String get cameraWifiPassword;

  /// No description provided for @setupCode.
  ///
  /// In en, this message translates to:
  /// **'Setup code, if your cane came with one'**
  String get setupCode;

  /// No description provided for @notSaved.
  ///
  /// In en, this message translates to:
  /// **'Not saved yet.'**
  String get notSaved;

  /// No description provided for @joinWifiNote.
  ///
  /// In en, this message translates to:
  /// **'Android joins automatically. On iPhone, join in Wi-Fi settings.'**
  String get joinWifiNote;

  /// No description provided for @saveWifi.
  ///
  /// In en, this message translates to:
  /// **'Save camera Wi-Fi'**
  String get saveWifi;

  /// No description provided for @sensorRememberFirst.
  ///
  /// In en, this message translates to:
  /// **'Remembers the first nearby sensor unit.'**
  String get sensorRememberFirst;

  /// No description provided for @sensorRemembered.
  ///
  /// In en, this message translates to:
  /// **'Sensor saved. Other canes are ignored.'**
  String get sensorRemembered;

  /// No description provided for @forgetSensor.
  ///
  /// In en, this message translates to:
  /// **'Forget this sensor unit'**
  String get forgetSensor;

  /// No description provided for @forgetSensorHint.
  ///
  /// In en, this message translates to:
  /// **'The next sensor unit found nearby takes its place'**
  String get forgetSensorHint;

  /// No description provided for @pauseGuidance.
  ///
  /// In en, this message translates to:
  /// **'Pause guidance'**
  String get pauseGuidance;

  /// No description provided for @startGuidance.
  ///
  /// In en, this message translates to:
  /// **'Start guidance'**
  String get startGuidance;

  /// No description provided for @aroundMe.
  ///
  /// In en, this message translates to:
  /// **'Around me'**
  String get aroundMe;

  /// No description provided for @aroundMeHint.
  ///
  /// In en, this message translates to:
  /// **'Speaks everything the cane can detect'**
  String get aroundMeHint;

  /// No description provided for @sos.
  ///
  /// In en, this message translates to:
  /// **'SOS'**
  String get sos;

  /// No description provided for @sosHint.
  ///
  /// In en, this message translates to:
  /// **'Counts down 5 seconds, then calls for help'**
  String get sosHint;

  /// No description provided for @caneConnected.
  ///
  /// In en, this message translates to:
  /// **'Cane connected'**
  String get caneConnected;

  /// No description provided for @sensorOnly.
  ///
  /// In en, this message translates to:
  /// **'Sensor unit only'**
  String get sensorOnly;

  /// No description provided for @cameraOnly.
  ///
  /// In en, this message translates to:
  /// **'Camera unit only'**
  String get cameraOnly;

  /// No description provided for @connectingCane.
  ///
  /// In en, this message translates to:
  /// **'Connecting to cane'**
  String get connectingCane;

  /// No description provided for @caneDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Cane not connected'**
  String get caneDisconnected;

  /// No description provided for @demo.
  ///
  /// In en, this message translates to:
  /// **'Demo'**
  String get demo;

  /// No description provided for @paused.
  ///
  /// In en, this message translates to:
  /// **'Guidance is paused'**
  String get paused;

  /// No description provided for @pausedSpoken.
  ///
  /// In en, this message translates to:
  /// **'Guidance is paused.'**
  String get pausedSpoken;

  /// No description provided for @pausedNote.
  ///
  /// In en, this message translates to:
  /// **'The cane does not vibrate on its own.'**
  String get pausedNote;

  /// No description provided for @offlineSpoken.
  ///
  /// In en, this message translates to:
  /// **'Cane not connected. No warnings are coming from the phone.'**
  String get offlineSpoken;

  /// No description provided for @offlineNote.
  ///
  /// In en, this message translates to:
  /// **'No alerts. Check that both units are on.'**
  String get offlineNote;

  /// No description provided for @clearSensorSpoken.
  ///
  /// In en, this message translates to:
  /// **'Path clear. Objects will not be named.'**
  String get clearSensorSpoken;

  /// No description provided for @clearSpoken.
  ///
  /// In en, this message translates to:
  /// **'Path clear.'**
  String get clearSpoken;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Path clear'**
  String get clear;

  /// No description provided for @cameraOnlyNote.
  ///
  /// In en, this message translates to:
  /// **'Camera only. Distances are rough, and drop-offs aren\'t detected.'**
  String get cameraOnlyNote;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @aboutPrefix.
  ///
  /// In en, this message translates to:
  /// **'About '**
  String get aboutPrefix;

  /// No description provided for @activity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get activity;

  /// No description provided for @show.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get show;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @cane.
  ///
  /// In en, this message translates to:
  /// **'Cane'**
  String get cane;

  /// No description provided for @emptyActivity.
  ///
  /// In en, this message translates to:
  /// **'Alerts show up here with time and distance.'**
  String get emptyActivity;

  /// No description provided for @urgent.
  ///
  /// In en, this message translates to:
  /// **'Urgent'**
  String get urgent;

  /// No description provided for @warning.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get warning;

  /// No description provided for @caution.
  ///
  /// In en, this message translates to:
  /// **'Caution'**
  String get caution;

  /// No description provided for @noted.
  ///
  /// In en, this message translates to:
  /// **'Noted'**
  String get noted;

  /// No description provided for @emergencyContact.
  ///
  /// In en, this message translates to:
  /// **'your emergency contact'**
  String get emergencyContact;

  /// No description provided for @caneDroppedQuestion.
  ///
  /// In en, this message translates to:
  /// **'The cane was dropped.\nAre you okay?'**
  String get caneDroppedQuestion;

  /// No description provided for @callingHelp.
  ///
  /// In en, this message translates to:
  /// **'Calling for help'**
  String get callingHelp;

  /// No description provided for @noContactCountdown.
  ///
  /// In en, this message translates to:
  /// **'No contact set. Calling out for help in'**
  String get noContactCountdown;

  /// No description provided for @imOkay.
  ///
  /// In en, this message translates to:
  /// **'I\'m okay'**
  String get imOkay;

  /// No description provided for @cancelHelpHint.
  ///
  /// In en, this message translates to:
  /// **'Cancels the call for help'**
  String get cancelHelpHint;

  /// No description provided for @helpRequested.
  ///
  /// In en, this message translates to:
  /// **'Help requested'**
  String get helpRequested;

  /// No description provided for @noContactActive.
  ///
  /// In en, this message translates to:
  /// **'No contact is set. Calling out to people nearby.'**
  String get noContactActive;

  /// No description provided for @endEmergency.
  ///
  /// In en, this message translates to:
  /// **'End emergency'**
  String get endEmergency;

  /// No description provided for @emergencyEnded.
  ///
  /// In en, this message translates to:
  /// **'Emergency ended.'**
  String get emergencyEnded;

  /// No description provided for @welcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'A cane that sees further'**
  String get welcomeTitle;

  /// No description provided for @welcomeOverhead.
  ///
  /// In en, this message translates to:
  /// **'Warns of obstacles at head height'**
  String get welcomeOverhead;

  /// No description provided for @welcomeObstacles.
  ///
  /// In en, this message translates to:
  /// **'Alerts you to nearby obstacles'**
  String get welcomeObstacles;

  /// No description provided for @welcomeSweep.
  ///
  /// In en, this message translates to:
  /// **'Sweep wide to scan farther'**
  String get welcomeSweep;

  /// No description provided for @continueAction.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueAction;

  /// No description provided for @padIntro.
  ///
  /// In en, this message translates to:
  /// **'How the pad feels'**
  String get padIntro;

  /// No description provided for @padIntroNote.
  ///
  /// In en, this message translates to:
  /// **'The buzzing side shows where. Faster means closer. All three means stop.'**
  String get padIntroNote;

  /// No description provided for @connectCane.
  ///
  /// In en, this message translates to:
  /// **'Connect your cane'**
  String get connectCane;

  /// No description provided for @connectIntro.
  ///
  /// In en, this message translates to:
  /// **'Turn both units on nearby. The app connects automatically.'**
  String get connectIntro;

  /// No description provided for @noBluetooth.
  ///
  /// In en, this message translates to:
  /// **'This phone has no Bluetooth, so it can\'t connect to a cane.'**
  String get noBluetooth;

  /// No description provided for @demoCane.
  ///
  /// In en, this message translates to:
  /// **'Demo cane'**
  String get demoCane;

  /// No description provided for @tryWithoutCane.
  ///
  /// In en, this message translates to:
  /// **'No cane yet? Try without one'**
  String get tryWithoutCane;

  /// No description provided for @contactTitle.
  ///
  /// In en, this message translates to:
  /// **'Emergency contact'**
  String get contactTitle;

  /// No description provided for @contactIntro.
  ///
  /// In en, this message translates to:
  /// **'Contacted after SOS or a dropped cane.\nYou can also add one later in Settings.'**
  String get contactIntro;

  /// No description provided for @finish.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get finish;

  /// No description provided for @skipSetup.
  ///
  /// In en, this message translates to:
  /// **'Skip setup'**
  String get skipSetup;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @testPad.
  ///
  /// In en, this message translates to:
  /// **'Test the pad'**
  String get testPad;

  /// No description provided for @whatCaneSees.
  ///
  /// In en, this message translates to:
  /// **'What the cane sees'**
  String get whatCaneSees;

  /// No description provided for @distanceSensor.
  ///
  /// In en, this message translates to:
  /// **'Distance sensor'**
  String get distanceSensor;

  /// No description provided for @ground.
  ///
  /// In en, this message translates to:
  /// **'Ground'**
  String get ground;

  /// No description provided for @obstacle.
  ///
  /// In en, this message translates to:
  /// **'Obstacle'**
  String get obstacle;

  /// No description provided for @overhead.
  ///
  /// In en, this message translates to:
  /// **'Overhead'**
  String get overhead;

  /// No description provided for @drop.
  ///
  /// In en, this message translates to:
  /// **'Drop'**
  String get drop;

  /// No description provided for @noReading.
  ///
  /// In en, this message translates to:
  /// **'No reading'**
  String get noReading;

  /// No description provided for @camera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get camera;

  /// No description provided for @noPicture.
  ///
  /// In en, this message translates to:
  /// **'No picture'**
  String get noPicture;

  /// No description provided for @simulatedCamera.
  ///
  /// In en, this message translates to:
  /// **'Simulated camera'**
  String get simulatedCamera;

  /// No description provided for @street.
  ///
  /// In en, this message translates to:
  /// **'Street'**
  String get street;

  /// No description provided for @sensorPower.
  ///
  /// In en, this message translates to:
  /// **'Sensor unit power'**
  String get sensorPower;

  /// No description provided for @sensorPowerNote.
  ///
  /// In en, this message translates to:
  /// **'Turn off for camera-only mode.'**
  String get sensorPowerNote;

  /// No description provided for @cameraPower.
  ///
  /// In en, this message translates to:
  /// **'Camera unit power'**
  String get cameraPower;

  /// No description provided for @cameraPowerNote.
  ///
  /// In en, this message translates to:
  /// **'Turn off for sensor-only mode.'**
  String get cameraPowerNote;

  /// No description provided for @brightSun.
  ///
  /// In en, this message translates to:
  /// **'Bright sunlight'**
  String get brightSun;

  /// No description provided for @brightSunNote.
  ///
  /// In en, this message translates to:
  /// **'Cuts the distance sensor\'s range to about 1 m.'**
  String get brightSunNote;

  /// No description provided for @pickUp.
  ///
  /// In en, this message translates to:
  /// **'Pick the cane up'**
  String get pickUp;

  /// No description provided for @dropCane.
  ///
  /// In en, this message translates to:
  /// **'Drop the cane'**
  String get dropCane;

  /// No description provided for @dropHint.
  ///
  /// In en, this message translates to:
  /// **'After 8 seconds on the ground, starts the fall countdown'**
  String get dropHint;

  /// No description provided for @sensorOnlySummary.
  ///
  /// In en, this message translates to:
  /// **'Sensor only. Distances and drop-offs work, but objects aren\'t named and the pad is off.'**
  String get sensorOnlySummary;

  /// No description provided for @cameraOnlySummary.
  ///
  /// In en, this message translates to:
  /// **'Camera only. Distances are rough, and drop-offs aren\'t detected.'**
  String get cameraOnlySummary;

  /// No description provided for @offlineSummary.
  ///
  /// In en, this message translates to:
  /// **'Guidance off. The cane does not vibrate on its own.'**
  String get offlineSummary;

  /// No description provided for @visionFailed.
  ///
  /// In en, this message translates to:
  /// **'Object recognition failed. Camera alerts are off.'**
  String get visionFailed;

  /// No description provided for @visionSlow.
  ///
  /// In en, this message translates to:
  /// **'Object recognition is too slow. Camera alerts are off.'**
  String get visionSlow;

  /// No description provided for @padFailedWarning.
  ///
  /// In en, this message translates to:
  /// **'Pad not responding. Alerts use the phone instead.'**
  String get padFailedWarning;

  /// No description provided for @padFaultWarning.
  ///
  /// In en, this message translates to:
  /// **'The pad has a motor fault. Alerts use the phone for now.'**
  String get padFaultWarning;

  /// No description provided for @connected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get connected;

  /// No description provided for @connectedNoData.
  ///
  /// In en, this message translates to:
  /// **'Connected, no data'**
  String get connectedNoData;

  /// No description provided for @connecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting'**
  String get connecting;

  /// No description provided for @disconnected.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get disconnected;

  /// No description provided for @connect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get connect;

  /// No description provided for @caneBattery.
  ///
  /// In en, this message translates to:
  /// **'Cane battery'**
  String get caneBattery;

  /// No description provided for @unavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get unavailable;

  /// No description provided for @charging.
  ///
  /// In en, this message translates to:
  /// **'Charging'**
  String get charging;

  /// No description provided for @lowBattery.
  ///
  /// In en, this message translates to:
  /// **'Low battery'**
  String get lowBattery;

  /// No description provided for @padNoAnswer.
  ///
  /// In en, this message translates to:
  /// **'The pad didn\'t answer. Check the cane connection.'**
  String get padNoAnswer;

  /// No description provided for @left.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get left;

  /// No description provided for @middle.
  ///
  /// In en, this message translates to:
  /// **'Middle'**
  String get middle;

  /// No description provided for @right.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get right;

  /// No description provided for @allPadHint.
  ///
  /// In en, this message translates to:
  /// **'Taps all three motors to demonstrate the stop warning'**
  String get allPadHint;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageNote.
  ///
  /// In en, this message translates to:
  /// **'Used for the app and spoken alerts.'**
  String get languageNote;

  /// No description provided for @guidanceStarted.
  ///
  /// In en, this message translates to:
  /// **'Guidance started'**
  String get guidanceStarted;

  /// No description provided for @guidancePaused.
  ///
  /// In en, this message translates to:
  /// **'Guidance paused'**
  String get guidancePaused;

  /// No description provided for @guidanceOn.
  ///
  /// In en, this message translates to:
  /// **'Guidance on.'**
  String get guidanceOn;

  /// No description provided for @guidanceOnStarting.
  ///
  /// In en, this message translates to:
  /// **'Guidance on. Object recognition is starting.'**
  String get guidanceOnStarting;

  /// No description provided for @guidanceOnVisionFailed.
  ///
  /// In en, this message translates to:
  /// **'Guidance on. Object recognition is not working.'**
  String get guidanceOnVisionFailed;

  /// No description provided for @guidanceOnNoCamera.
  ///
  /// In en, this message translates to:
  /// **'Guidance on. Camera unit is not connected.'**
  String get guidanceOnNoCamera;

  /// No description provided for @guidanceOnNoSensor.
  ///
  /// In en, this message translates to:
  /// **'Guidance on. Sensor unit is not connected.'**
  String get guidanceOnNoSensor;

  /// No description provided for @guidanceOnStartingNoSensor.
  ///
  /// In en, this message translates to:
  /// **'Guidance on. Object recognition is starting. The sensor unit is not connected.'**
  String get guidanceOnStartingNoSensor;

  /// No description provided for @guidanceOnFailedNoSensor.
  ///
  /// In en, this message translates to:
  /// **'Guidance on, but object recognition is not working and the sensor unit is not connected.'**
  String get guidanceOnFailedNoSensor;

  /// No description provided for @guidanceOnOffline.
  ///
  /// In en, this message translates to:
  /// **'Guidance on, but the cane is not connected.'**
  String get guidanceOnOffline;

  /// No description provided for @guidancePausedSpoken.
  ///
  /// In en, this message translates to:
  /// **'Guidance paused.'**
  String get guidancePausedSpoken;

  /// No description provided for @visionFailedNoSensor.
  ///
  /// In en, this message translates to:
  /// **'Object recognition is not working and the sensor unit is not connected.'**
  String get visionFailedNoSensor;

  /// No description provided for @caneNotConnectedSpoken.
  ///
  /// In en, this message translates to:
  /// **'The cane is not connected.'**
  String get caneNotConnectedSpoken;

  /// No description provided for @sceneCameraOnly.
  ///
  /// In en, this message translates to:
  /// **'Nothing recognized by the camera, which cannot tell whether the path is clear.'**
  String get sceneCameraOnly;

  /// No description provided for @sceneNothingNear.
  ///
  /// In en, this message translates to:
  /// **'Nothing detected close ahead. The distance sensor does not check for drop-offs.'**
  String get sceneNothingNear;

  /// No description provided for @nothingDetected.
  ///
  /// In en, this message translates to:
  /// **'Nothing detected'**
  String get nothingDetected;

  /// No description provided for @nothingInView.
  ///
  /// In en, this message translates to:
  /// **'nothing in view'**
  String get nothingInView;

  /// No description provided for @sceneClear.
  ///
  /// In en, this message translates to:
  /// **'Nothing detected. Path looks clear.'**
  String get sceneClear;

  /// No description provided for @visionNotWorking.
  ///
  /// In en, this message translates to:
  /// **'Object recognition is not working.'**
  String get visionNotWorking;

  /// No description provided for @cameraNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Camera unit is not connected.'**
  String get cameraNotConnected;

  /// No description provided for @sensorNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Sensor unit is not connected.'**
  String get sensorNotConnected;

  /// No description provided for @forHelp.
  ///
  /// In en, this message translates to:
  /// **'for help'**
  String get forHelp;

  /// No description provided for @fallQuestionSpoken.
  ///
  /// In en, this message translates to:
  /// **'The cane was dropped. Are you okay? '**
  String get fallQuestionSpoken;

  /// No description provided for @possibleFall.
  ///
  /// In en, this message translates to:
  /// **'Possible fall detected'**
  String get possibleFall;

  /// No description provided for @cancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled.'**
  String get cancelled;

  /// No description provided for @emergencyCancelled.
  ///
  /// In en, this message translates to:
  /// **'Emergency cancelled'**
  String get emergencyCancelled;

  /// No description provided for @recognitionBack.
  ///
  /// In en, this message translates to:
  /// **'Object recognition is back.'**
  String get recognitionBack;

  /// No description provided for @cameraBack.
  ///
  /// In en, this message translates to:
  /// **'Camera unit is back.'**
  String get cameraBack;

  /// No description provided for @bothConnected.
  ///
  /// In en, this message translates to:
  /// **'Both units connected'**
  String get bothConnected;

  /// No description provided for @recognitionReady.
  ///
  /// In en, this message translates to:
  /// **'Object recognition is ready.'**
  String get recognitionReady;

  /// No description provided for @sensorBack.
  ///
  /// In en, this message translates to:
  /// **'Sensor unit is back.'**
  String get sensorBack;

  /// No description provided for @caneConnectedSpoken.
  ///
  /// In en, this message translates to:
  /// **'Cane connected.'**
  String get caneConnectedSpoken;

  /// No description provided for @sensorConnected.
  ///
  /// In en, this message translates to:
  /// **'Sensor unit connected'**
  String get sensorConnected;

  /// No description provided for @recognitionStopped.
  ///
  /// In en, this message translates to:
  /// **'Object recognition stopped'**
  String get recognitionStopped;

  /// No description provided for @cameraLost.
  ///
  /// In en, this message translates to:
  /// **'Camera unit lost'**
  String get cameraLost;

  /// No description provided for @sensorConnectedVisionFailed.
  ///
  /// In en, this message translates to:
  /// **'Sensor unit connected. Object recognition is not working.'**
  String get sensorConnectedVisionFailed;

  /// No description provided for @sensorConnectedCameraOffline.
  ///
  /// In en, this message translates to:
  /// **'Sensor unit connected. Camera unit is still offline.'**
  String get sensorConnectedCameraOffline;

  /// No description provided for @recognitionStoppedSensorWorks.
  ///
  /// In en, this message translates to:
  /// **'Object recognition stopped. Distance sensing still works.'**
  String get recognitionStoppedSensorWorks;

  /// No description provided for @cameraLostSensorWorks.
  ///
  /// In en, this message translates to:
  /// **'Camera unit lost. Distance sensing still works.'**
  String get cameraLostSensorWorks;

  /// No description provided for @cameraConnected.
  ///
  /// In en, this message translates to:
  /// **'Camera unit connected'**
  String get cameraConnected;

  /// No description provided for @sensorLost.
  ///
  /// In en, this message translates to:
  /// **'Sensor unit lost'**
  String get sensorLost;

  /// No description provided for @recognitionReadySensorOffline.
  ///
  /// In en, this message translates to:
  /// **'Object recognition is ready. Sensor unit is still offline.'**
  String get recognitionReadySensorOffline;

  /// No description provided for @cameraConnectedSensorOffline.
  ///
  /// In en, this message translates to:
  /// **'Camera unit connected. Sensor unit is still offline.'**
  String get cameraConnectedSensorOffline;

  /// No description provided for @sensorLostCameraOnly.
  ///
  /// In en, this message translates to:
  /// **'Sensor unit lost. Camera only. Drop-offs and falls will not be detected.'**
  String get sensorLostCameraOnly;

  /// No description provided for @recognitionStoppedNoWarnings.
  ///
  /// In en, this message translates to:
  /// **'Object recognition stopped. No warnings from the phone.'**
  String get recognitionStoppedNoWarnings;

  /// No description provided for @caneDisconnectedEvent.
  ///
  /// In en, this message translates to:
  /// **'Cane disconnected'**
  String get caneDisconnectedEvent;

  /// No description provided for @caneDisconnectedNoWarnings.
  ///
  /// In en, this message translates to:
  /// **'Cane disconnected. No warnings from the phone.'**
  String get caneDisconnectedNoWarnings;

  /// No description provided for @noPad.
  ///
  /// In en, this message translates to:
  /// **'No pad can be reached'**
  String get noPad;

  /// No description provided for @noPadSensorOnlyEvent.
  ///
  /// In en, this message translates to:
  /// **'No pad: camera unit not connected'**
  String get noPadSensorOnlyEvent;

  /// No description provided for @phoneVibratesInstead.
  ///
  /// In en, this message translates to:
  /// **'The phone vibrates instead'**
  String get phoneVibratesInstead;

  /// No description provided for @warningsSpokenOnly.
  ///
  /// In en, this message translates to:
  /// **'Warnings are spoken only'**
  String get warningsSpokenOnly;

  /// No description provided for @noPadSensorOnly.
  ///
  /// In en, this message translates to:
  /// **'The cane pad is off. It needs the camera unit, which is not connected. Warnings are spoken only.'**
  String get noPadSensorOnly;

  /// No description provided for @noPadSensorOnlyPhone.
  ///
  /// In en, this message translates to:
  /// **'The cane pad is off. It needs the camera unit, which is not connected. The phone will vibrate instead.'**
  String get noPadSensorOnlyPhone;

  /// No description provided for @helpNeeded.
  ///
  /// In en, this message translates to:
  /// **'Help needed.'**
  String get helpNeeded;

  /// No description provided for @noContactHelp.
  ///
  /// In en, this message translates to:
  /// **'No emergency contact is set. Help needed.'**
  String get noContactHelp;

  /// No description provided for @fallReason.
  ///
  /// In en, this message translates to:
  /// **'A possible fall was detected.'**
  String get fallReason;

  /// No description provided for @manualReason.
  ///
  /// In en, this message translates to:
  /// **'Help was requested from the app.'**
  String get manualReason;

  /// No description provided for @contactNotified.
  ///
  /// In en, this message translates to:
  /// **'Emergency contact notified'**
  String get contactNotified;

  /// No description provided for @noContact.
  ///
  /// In en, this message translates to:
  /// **'No emergency contact set'**
  String get noContact;

  /// No description provided for @contactFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not reach emergency contact'**
  String get contactFailed;

  /// No description provided for @padMotorFaultPhone.
  ///
  /// In en, this message translates to:
  /// **'The cane pad has a motor fault. The phone will vibrate instead.'**
  String get padMotorFaultPhone;

  /// No description provided for @padMotorFault.
  ///
  /// In en, this message translates to:
  /// **'The cane pad has a motor fault.'**
  String get padMotorFault;

  /// No description provided for @padNoResponsePhone.
  ///
  /// In en, this message translates to:
  /// **'The cane pad is not responding. The phone will vibrate instead.'**
  String get padNoResponsePhone;

  /// No description provided for @padNoResponse.
  ///
  /// In en, this message translates to:
  /// **'The cane pad is not responding.'**
  String get padNoResponse;

  /// No description provided for @fieldInactive.
  ///
  /// In en, this message translates to:
  /// **'Field view. Not active.'**
  String get fieldInactive;

  /// No description provided for @noData.
  ///
  /// In en, this message translates to:
  /// **'no data'**
  String get noData;

  /// No description provided for @onlyGround.
  ///
  /// In en, this message translates to:
  /// **'only ground in view'**
  String get onlyGround;

  /// No description provided for @recognitionStarting.
  ///
  /// In en, this message translates to:
  /// **'starting recognition'**
  String get recognitionStarting;

  /// No description provided for @recognitionTooSlow.
  ///
  /// In en, this message translates to:
  /// **'pictures cannot be recognised in time'**
  String get recognitionTooSlow;

  /// No description provided for @nothingRecognised.
  ///
  /// In en, this message translates to:
  /// **'nothing recognised'**
  String get nothingRecognised;

  /// No description provided for @city.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get city;

  /// No description provided for @quiet.
  ///
  /// In en, this message translates to:
  /// **'Quiet'**
  String get quiet;

  /// No description provided for @crossing.
  ///
  /// In en, this message translates to:
  /// **'Crossing'**
  String get crossing;

  /// No description provided for @cityDescription.
  ///
  /// In en, this message translates to:
  /// **'Pole, people, low branch, cyclist, parked cars, stairs down.'**
  String get cityDescription;

  /// No description provided for @quietDescription.
  ///
  /// In en, this message translates to:
  /// **'Clear path to verify the cane stays quiet.'**
  String get quietDescription;

  /// No description provided for @crossingDescription.
  ///
  /// In en, this message translates to:
  /// **'Passing cars, a bus, and crossing pedestrians.'**
  String get crossingDescription;

  /// No description provided for @obstacles.
  ///
  /// In en, this message translates to:
  /// **'Obstacles'**
  String get obstacles;

  /// No description provided for @overheadObstacles.
  ///
  /// In en, this message translates to:
  /// **'Overhead obstacles'**
  String get overheadObstacles;

  /// No description provided for @dropOffs.
  ///
  /// In en, this message translates to:
  /// **'Drop-offs'**
  String get dropOffs;

  /// No description provided for @people.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get people;

  /// No description provided for @vehicles.
  ///
  /// In en, this message translates to:
  /// **'Cars, buses and trucks'**
  String get vehicles;

  /// No description provided for @cycles.
  ///
  /// In en, this message translates to:
  /// **'Bicycles and motorcycles'**
  String get cycles;

  /// No description provided for @animals.
  ///
  /// In en, this message translates to:
  /// **'Animals'**
  String get animals;

  /// No description provided for @seating.
  ///
  /// In en, this message translates to:
  /// **'Benches and chairs'**
  String get seating;

  /// No description provided for @fixtures.
  ///
  /// In en, this message translates to:
  /// **'Hydrants, signs and planters'**
  String get fixtures;

  /// No description provided for @zoneLeft.
  ///
  /// In en, this message translates to:
  /// **'on your left'**
  String get zoneLeft;

  /// No description provided for @zoneCenter.
  ///
  /// In en, this message translates to:
  /// **'ahead'**
  String get zoneCenter;

  /// No description provided for @zoneRight.
  ///
  /// In en, this message translates to:
  /// **'on your right'**
  String get zoneRight;

  /// No description provided for @ahead.
  ///
  /// In en, this message translates to:
  /// **'Ahead'**
  String get ahead;

  /// No description provided for @veryClose.
  ///
  /// In en, this message translates to:
  /// **'very close'**
  String get veryClose;

  /// No description provided for @sensorUnit.
  ///
  /// In en, this message translates to:
  /// **'Sensor unit'**
  String get sensorUnit;

  /// No description provided for @cameraUnit.
  ///
  /// In en, this message translates to:
  /// **'Camera unit'**
  String get cameraUnit;

  /// No description provided for @watching.
  ///
  /// In en, this message translates to:
  /// **'Watching {range} ahead.'**
  String watching(String range);

  /// No description provided for @watchingUnnamed.
  ///
  /// In en, this message translates to:
  /// **'Watching {range} ahead, without naming objects.'**
  String watchingUnnamed(String range);

  /// No description provided for @opensOverview.
  ///
  /// In en, this message translates to:
  /// **'{status}. Opens overview.'**
  String opensOverview(String status);

  /// No description provided for @stepPosition.
  ///
  /// In en, this message translates to:
  /// **'Step {index} of {total}'**
  String stepPosition(int index, int total);

  /// No description provided for @seconds.
  ///
  /// In en, this message translates to:
  /// **'{count} s'**
  String seconds(int count);

  /// No description provided for @secondsSpoken.
  ///
  /// In en, this message translates to:
  /// **'{count} seconds'**
  String secondsSpoken(int count);

  /// No description provided for @contactingIn.
  ///
  /// In en, this message translates to:
  /// **'Contacting {name} in'**
  String contactingIn(String name);

  /// No description provided for @reachingContact.
  ///
  /// In en, this message translates to:
  /// **'Reaching {name}…'**
  String reachingContact(String name);

  /// No description provided for @messageReady.
  ///
  /// In en, this message translates to:
  /// **'Location message ready for {name}. Calling out nearby.'**
  String messageReady(String name);

  /// No description provided for @couldNotReach.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach {name}. Calling out nearby.'**
  String couldNotReach(String name);

  /// No description provided for @decrease.
  ///
  /// In en, this message translates to:
  /// **'Decrease {label}'**
  String decrease(String label);

  /// No description provided for @increase.
  ///
  /// In en, this message translates to:
  /// **'Increase {label}'**
  String increase(String label);

  /// No description provided for @tapMotor.
  ///
  /// In en, this message translates to:
  /// **'Taps the {label} motor once'**
  String tapMotor(String label);

  /// No description provided for @connectUnit.
  ///
  /// In en, this message translates to:
  /// **'Connect {name}'**
  String connectUnit(String name);

  /// No description provided for @countdownStarted.
  ///
  /// In en, this message translates to:
  /// **'Countdown started, {count} seconds'**
  String countdownStarted(int count);

  /// No description provided for @emergencyCountdownSpoken.
  ///
  /// In en, this message translates to:
  /// **'{lead}Calling {name} in {count} seconds. Press I am okay to cancel.'**
  String emergencyCountdownSpoken(String lead, String name, int count);

  /// No description provided for @contactingNow.
  ///
  /// In en, this message translates to:
  /// **'Contacting {name} now.'**
  String contactingNow(String name);

  /// No description provided for @estimatedDistance.
  ///
  /// In en, this message translates to:
  /// **'About {distance}'**
  String estimatedDistance(String distance);

  /// No description provided for @padDriverFault.
  ///
  /// In en, this message translates to:
  /// **'{name} pad driver reports a fault'**
  String padDriverFault(String name);

  /// No description provided for @padDriverRecovered.
  ///
  /// In en, this message translates to:
  /// **'{name} pad driver fault cleared'**
  String padDriverRecovered(String name);

  /// No description provided for @padResponding.
  ///
  /// In en, this message translates to:
  /// **'{name} pad is responding again'**
  String padResponding(String name);

  /// No description provided for @padBack.
  ///
  /// In en, this message translates to:
  /// **'{name} pad is back.'**
  String padBack(String name);

  /// No description provided for @padNotResponding.
  ///
  /// In en, this message translates to:
  /// **'{name} pad is not responding'**
  String padNotResponding(String name);

  /// No description provided for @unitBatteryLow.
  ///
  /// In en, this message translates to:
  /// **'{name} battery low, {percent}%.'**
  String unitBatteryLow(String name, int percent);

  /// No description provided for @fieldClear.
  ///
  /// In en, this message translates to:
  /// **'{zone} clear.'**
  String fieldClear(String zone);

  /// No description provided for @fieldHazard.
  ///
  /// In en, this message translates to:
  /// **'{zone}: {name}, {distance}.'**
  String fieldHazard(String zone, String name, String distance);

  /// No description provided for @fieldDescription.
  ///
  /// In en, this message translates to:
  /// **'Field view. {description}'**
  String fieldDescription(String description);

  /// No description provided for @sensorDescription.
  ///
  /// In en, this message translates to:
  /// **'Distance sensor: {sensor}. Camera: {camera}.'**
  String sensorDescription(String sensor, String camera);

  /// No description provided for @sensorZones.
  ///
  /// In en, this message translates to:
  /// **'{obstacles} zones show an obstacle, {drops} show a drop'**
  String sensorZones(int obstacles, int drops);

  /// No description provided for @sampleAlert.
  ///
  /// In en, this message translates to:
  /// **'Person ahead.'**
  String get sampleAlert;

  /// No description provided for @person.
  ///
  /// In en, this message translates to:
  /// **'person'**
  String get person;

  /// No description provided for @bicycle.
  ///
  /// In en, this message translates to:
  /// **'bicycle'**
  String get bicycle;

  /// No description provided for @motorcycle.
  ///
  /// In en, this message translates to:
  /// **'motorcycle'**
  String get motorcycle;

  /// No description provided for @car.
  ///
  /// In en, this message translates to:
  /// **'car'**
  String get car;

  /// No description provided for @bus.
  ///
  /// In en, this message translates to:
  /// **'bus'**
  String get bus;

  /// No description provided for @truck.
  ///
  /// In en, this message translates to:
  /// **'truck'**
  String get truck;

  /// No description provided for @dog.
  ///
  /// In en, this message translates to:
  /// **'dog'**
  String get dog;

  /// No description provided for @cat.
  ///
  /// In en, this message translates to:
  /// **'cat'**
  String get cat;

  /// No description provided for @bench.
  ///
  /// In en, this message translates to:
  /// **'bench'**
  String get bench;

  /// No description provided for @chair.
  ///
  /// In en, this message translates to:
  /// **'chair'**
  String get chair;

  /// No description provided for @couch.
  ///
  /// In en, this message translates to:
  /// **'couch'**
  String get couch;

  /// No description provided for @fireHydrant.
  ///
  /// In en, this message translates to:
  /// **'fire hydrant'**
  String get fireHydrant;

  /// No description provided for @parkingMeter.
  ///
  /// In en, this message translates to:
  /// **'parking meter'**
  String get parkingMeter;

  /// No description provided for @pottedPlant.
  ///
  /// In en, this message translates to:
  /// **'potted plant'**
  String get pottedPlant;

  /// No description provided for @obstacleNoun.
  ///
  /// In en, this message translates to:
  /// **'obstacle'**
  String get obstacleNoun;

  /// No description provided for @overheadNoun.
  ///
  /// In en, this message translates to:
  /// **'overhead obstacle'**
  String get overheadNoun;

  /// No description provided for @dropOffNoun.
  ///
  /// In en, this message translates to:
  /// **'drop-off'**
  String get dropOffNoun;

  /// No description provided for @pole.
  ///
  /// In en, this message translates to:
  /// **'pole'**
  String get pole;

  /// No description provided for @branch.
  ///
  /// In en, this message translates to:
  /// **'branch'**
  String get branch;

  /// No description provided for @barricade.
  ///
  /// In en, this message translates to:
  /// **'barricade'**
  String get barricade;

  /// No description provided for @bollard.
  ///
  /// In en, this message translates to:
  /// **'bollard'**
  String get bollard;

  /// No description provided for @cart.
  ///
  /// In en, this message translates to:
  /// **'cart'**
  String get cart;

  /// No description provided for @kiosk.
  ///
  /// In en, this message translates to:
  /// **'kiosk'**
  String get kiosk;

  /// No description provided for @signBoard.
  ///
  /// In en, this message translates to:
  /// **'sign board'**
  String get signBoard;

  /// No description provided for @utilityBox.
  ///
  /// In en, this message translates to:
  /// **'utility box'**
  String get utilityBox;

  /// No description provided for @scooter.
  ///
  /// In en, this message translates to:
  /// **'scooter'**
  String get scooter;

  /// No description provided for @busStop.
  ///
  /// In en, this message translates to:
  /// **'bus stop'**
  String get busStop;

  /// No description provided for @stroller.
  ///
  /// In en, this message translates to:
  /// **'stroller'**
  String get stroller;

  /// No description provided for @table.
  ///
  /// In en, this message translates to:
  /// **'table'**
  String get table;

  /// No description provided for @trafficLight.
  ///
  /// In en, this message translates to:
  /// **'traffic light'**
  String get trafficLight;

  /// No description provided for @signalBox.
  ///
  /// In en, this message translates to:
  /// **'signal box'**
  String get signalBox;

  /// No description provided for @trafficSign.
  ///
  /// In en, this message translates to:
  /// **'traffic sign'**
  String get trafficSign;

  /// No description provided for @tree.
  ///
  /// In en, this message translates to:
  /// **'tree'**
  String get tree;

  /// No description provided for @wheelchair.
  ///
  /// In en, this message translates to:
  /// **'wheelchair'**
  String get wheelchair;

  /// No description provided for @shelf.
  ///
  /// In en, this message translates to:
  /// **'shelf'**
  String get shelf;

  /// No description provided for @trashBin.
  ///
  /// In en, this message translates to:
  /// **'trash bin'**
  String get trashBin;

  /// No description provided for @bag.
  ///
  /// In en, this message translates to:
  /// **'bag'**
  String get bag;

  /// No description provided for @box.
  ///
  /// In en, this message translates to:
  /// **'box'**
  String get box;

  /// No description provided for @door.
  ///
  /// In en, this message translates to:
  /// **'door'**
  String get door;

  /// No description provided for @printer.
  ///
  /// In en, this message translates to:
  /// **'printer'**
  String get printer;

  /// No description provided for @bed.
  ///
  /// In en, this message translates to:
  /// **'bed'**
  String get bed;

  /// No description provided for @whiteboard.
  ///
  /// In en, this message translates to:
  /// **'whiteboard'**
  String get whiteboard;

  /// No description provided for @oneMeter.
  ///
  /// In en, this message translates to:
  /// **'1 meter'**
  String get oneMeter;

  /// No description provided for @approaching.
  ///
  /// In en, this message translates to:
  /// **', approaching'**
  String get approaching;

  /// No description provided for @metersSpoken.
  ///
  /// In en, this message translates to:
  /// **'{value} meters'**
  String metersSpoken(String value);

  /// No description provided for @feetSpoken.
  ///
  /// In en, this message translates to:
  /// **'{value} feet'**
  String feetSpoken(int value);

  /// No description provided for @hazardHeadline.
  ///
  /// In en, this message translates to:
  /// **'{name} {zone}'**
  String hazardHeadline(String name, String zone);

  /// No description provided for @stopSpoken.
  ///
  /// In en, this message translates to:
  /// **'Stop. {headline}.'**
  String stopSpoken(String headline);

  /// No description provided for @hazardSpoken.
  ///
  /// In en, this message translates to:
  /// **'{headline}{approaching}.'**
  String hazardSpoken(String headline, String approaching);

  /// No description provided for @hazardBrief.
  ///
  /// In en, this message translates to:
  /// **'{headline}.'**
  String hazardBrief(String headline);

  /// No description provided for @danger.
  ///
  /// In en, this message translates to:
  /// **'Danger'**
  String get danger;

  /// No description provided for @pickedUpCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cane picked up. Cancelled.'**
  String get pickedUpCancelled;

  /// No description provided for @languageKorean.
  ///
  /// In en, this message translates to:
  /// **'한국어'**
  String get languageKorean;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @wordmark.
  ///
  /// In en, this message translates to:
  /// **'Naedim'**
  String get wordmark;

  /// No description provided for @connectionProblem.
  ///
  /// In en, this message translates to:
  /// **'Connection problem. Check power and Settings.'**
  String get connectionProblem;

  /// No description provided for @pairingBoth.
  ///
  /// In en, this message translates to:
  /// **'Enter camera Wi-Fi name and password.'**
  String get pairingBoth;

  /// No description provided for @pairingName.
  ///
  /// In en, this message translates to:
  /// **'Enter camera Wi-Fi name.'**
  String get pairingName;

  /// No description provided for @pairingNameLong.
  ///
  /// In en, this message translates to:
  /// **'That Wi-Fi name is too long.'**
  String get pairingNameLong;

  /// No description provided for @pairingPasswordCharacters.
  ///
  /// In en, this message translates to:
  /// **'Password allows English letters, digits, spaces, and symbols only.'**
  String get pairingPasswordCharacters;

  /// No description provided for @pairingPasswordLength.
  ///
  /// In en, this message translates to:
  /// **'Password must be 12–63 characters.'**
  String get pairingPasswordLength;

  /// No description provided for @bluetoothPermission.
  ///
  /// In en, this message translates to:
  /// **'Allow Bluetooth permission in system settings.'**
  String get bluetoothPermission;

  /// No description provided for @bluetoothOff.
  ///
  /// In en, this message translates to:
  /// **'Turn on Bluetooth to connect.'**
  String get bluetoothOff;

  /// No description provided for @bluetoothUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This phone has no Bluetooth LE.'**
  String get bluetoothUnsupported;

  /// No description provided for @bluetoothNotReady.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth is not ready yet.'**
  String get bluetoothNotReady;

  /// No description provided for @bluetoothRetry.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth error. Trying again.'**
  String get bluetoothRetry;

  /// No description provided for @sensorNotFound.
  ///
  /// In en, this message translates to:
  /// **'Sensor unit not found. Check power and range.'**
  String get sensorNotFound;

  /// No description provided for @boundSensorNotFound.
  ///
  /// In en, this message translates to:
  /// **'Saved sensor not found. Check power, or forget it in Settings.'**
  String get boundSensorNotFound;

  /// No description provided for @linkDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected.'**
  String get linkDisconnected;

  /// No description provided for @sensorVersionMissing.
  ///
  /// In en, this message translates to:
  /// **'Sensor firmware unknown. Restart it or update cane and app.'**
  String get sensorVersionMissing;

  /// No description provided for @sensorVersionMismatch.
  ///
  /// In en, this message translates to:
  /// **'Sensor firmware mismatch. Update cane and app together.'**
  String get sensorVersionMismatch;

  /// No description provided for @cameraVersionMissing.
  ///
  /// In en, this message translates to:
  /// **'Camera firmware unknown. Restart it or update cane and app.'**
  String get cameraVersionMissing;

  /// No description provided for @cameraNotAnswering.
  ///
  /// In en, this message translates to:
  /// **'The camera isn\'t answering. Check its power.'**
  String get cameraNotAnswering;

  /// No description provided for @cameraNotReachable.
  ///
  /// In en, this message translates to:
  /// **'Camera unreachable. Check power and Wi-Fi.'**
  String get cameraNotReachable;

  /// No description provided for @cameraRetry.
  ///
  /// In en, this message translates to:
  /// **'Camera connection error. Trying again.'**
  String get cameraRetry;

  /// No description provided for @cameraVersionMismatch.
  ///
  /// In en, this message translates to:
  /// **'Camera firmware mismatch. Update cane and app together.'**
  String get cameraVersionMismatch;

  /// No description provided for @cameraNotSetup.
  ///
  /// In en, this message translates to:
  /// **'The camera isn\'t set up. Enter its Wi-Fi in Settings.'**
  String get cameraNotSetup;

  /// No description provided for @cameraWifiNotFound.
  ///
  /// In en, this message translates to:
  /// **'Camera Wi-Fi not found. Check power and Settings.'**
  String get cameraWifiNotFound;

  /// No description provided for @cameraWifiFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not join the camera unit Wi-Fi.'**
  String get cameraWifiFailed;

  /// No description provided for @serviceTitle.
  ///
  /// In en, this message translates to:
  /// **'Naedim is active'**
  String get serviceTitle;

  /// No description provided for @serviceText.
  ///
  /// In en, this message translates to:
  /// **'Guiding you, or handling an emergency. Tap to open.'**
  String get serviceText;

  /// No description provided for @serviceChannel.
  ///
  /// In en, this message translates to:
  /// **'Guidance'**
  String get serviceChannel;

  /// No description provided for @serviceChannelDescription.
  ///
  /// In en, this message translates to:
  /// **'Shown while the app is guiding.'**
  String get serviceChannelDescription;

  /// No description provided for @locationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'My location could not be determined.'**
  String get locationUnavailable;

  /// No description provided for @automaticMessage.
  ///
  /// In en, this message translates to:
  /// **'This is an automatic message from Naedim. {reason} {location}'**
  String automaticMessage(String reason, String location);

  /// No description provided for @currentLocation.
  ///
  /// In en, this message translates to:
  /// **'I am here: {link}'**
  String currentLocation(String link);

  /// No description provided for @lastLocation.
  ///
  /// In en, this message translates to:
  /// **'My last known position, {age} ago: {link}'**
  String lastLocation(String age, String link);

  /// No description provided for @minutes.
  ///
  /// In en, this message translates to:
  /// **'{count} minutes'**
  String minutes(int count);

  /// No description provided for @hours.
  ///
  /// In en, this message translates to:
  /// **'{count} hours'**
  String hours(int count);

  /// No description provided for @lookingAhead.
  ///
  /// In en, this message translates to:
  /// **'Looking ahead.'**
  String get lookingAhead;

  /// No description provided for @lookAheadNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing recognized further ahead.'**
  String get lookAheadNothing;

  /// No description provided for @lookAheadGroundLevel.
  ///
  /// In en, this message translates to:
  /// **'Nearby ground looks level.'**
  String get lookAheadGroundLevel;

  /// No description provided for @lookAheadGroundUnknown.
  ///
  /// In en, this message translates to:
  /// **'Nearby ground is not being checked.'**
  String get lookAheadGroundUnknown;

  /// No description provided for @lookAheadNoCamera.
  ///
  /// In en, this message translates to:
  /// **'The camera is not working, so nothing further ahead was checked.'**
  String get lookAheadNoCamera;

  /// No description provided for @lookAheadCaveat.
  ///
  /// In en, this message translates to:
  /// **'The camera cannot detect curbs, steps or poles.'**
  String get lookAheadCaveat;

  /// No description provided for @lookAheadEvent.
  ///
  /// In en, this message translates to:
  /// **'Looked ahead'**
  String get lookAheadEvent;

  /// No description provided for @lookAheadSetting.
  ///
  /// In en, this message translates to:
  /// **'Look ahead when I sweep wide'**
  String get lookAheadSetting;

  /// No description provided for @lookAheadNote.
  ///
  /// In en, this message translates to:
  /// **'Hear what\'s further ahead.'**
  String get lookAheadNote;

  /// No description provided for @sweepCalibration.
  ///
  /// In en, this message translates to:
  /// **'Sweep calibration'**
  String get sweepCalibration;

  /// No description provided for @sweepCalibrationNote.
  ///
  /// In en, this message translates to:
  /// **'Learns your usual and wide sweeps. Do this somewhere safe.'**
  String get sweepCalibrationNote;

  /// No description provided for @startCalibration.
  ///
  /// In en, this message translates to:
  /// **'Start calibration'**
  String get startCalibration;

  /// No description provided for @forgetCalibration.
  ///
  /// In en, this message translates to:
  /// **'Forget calibration'**
  String get forgetCalibration;

  /// No description provided for @calibrationNone.
  ///
  /// In en, this message translates to:
  /// **'Learns your sweep automatically as you walk.'**
  String get calibrationNone;

  /// No description provided for @calibrationSaved.
  ///
  /// In en, this message translates to:
  /// **'Usual sweep {usual}°, wide sweep {wide}°.'**
  String calibrationSaved(int usual, int wide);

  /// No description provided for @calibrationUsualStatus.
  ///
  /// In en, this message translates to:
  /// **'Sweep the way you normally do. {count} more strokes.'**
  String calibrationUsualStatus(int count);

  /// No description provided for @calibrationWideStatus.
  ///
  /// In en, this message translates to:
  /// **'Now sweep wider, as if unsure. {count} more strokes.'**
  String calibrationWideStatus(int count);

  /// No description provided for @calibrationUsualSpoken.
  ///
  /// In en, this message translates to:
  /// **'Sweep the cane the way you normally do while walking.'**
  String get calibrationUsualSpoken;

  /// No description provided for @calibrationWideSpoken.
  ///
  /// In en, this message translates to:
  /// **'Now sweep wider, the way you would when unsure what is ahead.'**
  String get calibrationWideSpoken;

  /// No description provided for @calibrationDoneSpoken.
  ///
  /// In en, this message translates to:
  /// **'Calibration saved. Usual sweep {usual} degrees, wide sweep {wide} degrees.'**
  String calibrationDoneSpoken(int usual, int wide);

  /// No description provided for @calibrationTooFewSpoken.
  ///
  /// In en, this message translates to:
  /// **'Calibration stopped. No regular sweeps were found. Check that the sensor unit is connected, then try again.'**
  String get calibrationTooFewSpoken;

  /// No description provided for @calibrationNotWiderSpoken.
  ///
  /// In en, this message translates to:
  /// **'Calibration stopped. The wide sweeps were too close to your usual ones. Try again with bigger sweeps.'**
  String get calibrationNotWiderSpoken;

  /// No description provided for @calibrationCancelledSpoken.
  ///
  /// In en, this message translates to:
  /// **'Calibration cancelled.'**
  String get calibrationCancelledSpoken;

  /// No description provided for @calibrationNeedsSensor.
  ///
  /// In en, this message translates to:
  /// **'Connect the sensor unit to calibrate.'**
  String get calibrationNeedsSensor;

  /// No description provided for @caneMotion.
  ///
  /// In en, this message translates to:
  /// **'Cane motion'**
  String get caneMotion;

  /// No description provided for @motionUnknown.
  ///
  /// In en, this message translates to:
  /// **'Motion unknown'**
  String get motionUnknown;

  /// No description provided for @motionStationary.
  ///
  /// In en, this message translates to:
  /// **'Stationary'**
  String get motionStationary;

  /// No description provided for @motionMoving.
  ///
  /// In en, this message translates to:
  /// **'Moving'**
  String get motionMoving;

  /// No description provided for @motionSweeping.
  ///
  /// In en, this message translates to:
  /// **'Sweeping'**
  String get motionSweeping;

  /// No description provided for @motionWideSweeping.
  ///
  /// In en, this message translates to:
  /// **'Wide sweep'**
  String get motionWideSweeping;

  /// No description provided for @motionLookingAhead.
  ///
  /// In en, this message translates to:
  /// **'Looking ahead'**
  String get motionLookingAhead;

  /// No description provided for @sweepWidth.
  ///
  /// In en, this message translates to:
  /// **'Sweep width'**
  String get sweepWidth;

  /// No description provided for @sweepBaseline.
  ///
  /// In en, this message translates to:
  /// **'Baseline'**
  String get sweepBaseline;

  /// No description provided for @sweepWideThreshold.
  ///
  /// In en, this message translates to:
  /// **'Wide threshold'**
  String get sweepWideThreshold;

  /// No description provided for @sweepHeading.
  ///
  /// In en, this message translates to:
  /// **'Heading'**
  String get sweepHeading;

  /// No description provided for @sweepGyro.
  ///
  /// In en, this message translates to:
  /// **'Gyro'**
  String get sweepGyro;

  /// No description provided for @sweepOffset.
  ///
  /// In en, this message translates to:
  /// **'Sweep offset'**
  String get sweepOffset;

  /// No description provided for @sweepLastStroke.
  ///
  /// In en, this message translates to:
  /// **'Last stroke'**
  String get sweepLastStroke;

  /// No description provided for @strokeValid.
  ///
  /// In en, this message translates to:
  /// **'valid'**
  String get strokeValid;

  /// No description provided for @strokeInvalid.
  ///
  /// In en, this message translates to:
  /// **'invalid'**
  String get strokeInvalid;

  /// No description provided for @imuSamples.
  ///
  /// In en, this message translates to:
  /// **'IMU samples'**
  String get imuSamples;

  /// No description provided for @imuGaps.
  ///
  /// In en, this message translates to:
  /// **'IMU gaps'**
  String get imuGaps;

  /// No description provided for @sweepWide.
  ///
  /// In en, this message translates to:
  /// **'Sweep wide'**
  String get sweepWide;

  /// No description provided for @sweepWideNote.
  ///
  /// In en, this message translates to:
  /// **'Simulates a wide sweep to trigger Look ahead.'**
  String get sweepWideNote;

  /// No description provided for @testBed.
  ///
  /// In en, this message translates to:
  /// **'Phone test bed'**
  String get testBed;

  /// No description provided for @testBedNote.
  ///
  /// In en, this message translates to:
  /// **'Changes here pause guidance. Tap Start to resume. Thresholds stay provisional until measured on hardware.'**
  String get testBedNote;

  /// No description provided for @inferenceTime.
  ///
  /// In en, this message translates to:
  /// **'Last inference'**
  String get inferenceTime;

  /// No description provided for @inferenceError.
  ///
  /// In en, this message translates to:
  /// **'Inference error'**
  String get inferenceError;

  /// No description provided for @runBenchmark.
  ///
  /// In en, this message translates to:
  /// **'Benchmark selected model'**
  String get runBenchmark;

  /// No description provided for @benchmarkRunning.
  ///
  /// In en, this message translates to:
  /// **'Benchmark running…'**
  String get benchmarkRunning;

  /// No description provided for @copyReport.
  ///
  /// In en, this message translates to:
  /// **'Copy benchmark report'**
  String get copyReport;

  /// No description provided for @cameraSource.
  ///
  /// In en, this message translates to:
  /// **'Camera source'**
  String get cameraSource;

  /// No description provided for @espCamera.
  ///
  /// In en, this message translates to:
  /// **'ESP32-CAM'**
  String get espCamera;

  /// No description provided for @phoneCamera.
  ///
  /// In en, this message translates to:
  /// **'Phone camera'**
  String get phoneCamera;

  /// No description provided for @phoneCameraError.
  ///
  /// In en, this message translates to:
  /// **'Camera error. Retry by selecting the camera source again.'**
  String get phoneCameraError;

  /// No description provided for @lookAheadAction.
  ///
  /// In en, this message translates to:
  /// **'Look ahead'**
  String get lookAheadAction;

  /// No description provided for @lookAheadManualNote.
  ///
  /// In en, this message translates to:
  /// **'Hold the cane straight ahead. Left and right are relative to the camera.'**
  String get lookAheadManualNote;

  /// No description provided for @lookAheadUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Look ahead needs guidance, Standard or Full voice, and Look ahead turned on. Wait 8 seconds between tries.'**
  String get lookAheadUnavailable;

  /// No description provided for @lookAheadDetailUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The detail picture was unavailable. Nothing further ahead was checked.'**
  String get lookAheadDetailUnavailable;

  /// No description provided for @lookAheadUnavailableEvent.
  ///
  /// In en, this message translates to:
  /// **'Look-ahead unavailable'**
  String get lookAheadUnavailableEvent;

  /// No description provided for @fieldUnknown.
  ///
  /// In en, this message translates to:
  /// **'{zone}: no obstacle recognized; ground unchecked.'**
  String fieldUnknown(String zone);

  /// No description provided for @notSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get notSet;

  /// No description provided for @voiceOff.
  ///
  /// In en, this message translates to:
  /// **'Spoken alerts off'**
  String get voiceOff;

  /// No description provided for @nameObjectsShort.
  ///
  /// In en, this message translates to:
  /// **'Named objects'**
  String get nameObjectsShort;

  /// No description provided for @namedCount.
  ///
  /// In en, this message translates to:
  /// **'{on} of {total}'**
  String namedCount(int on, int total);

  /// No description provided for @settingsGroupGuidance.
  ///
  /// In en, this message translates to:
  /// **'Guidance'**
  String get settingsGroupGuidance;

  /// No description provided for @settingsGroupSafety.
  ///
  /// In en, this message translates to:
  /// **'Safety and cane'**
  String get settingsGroupSafety;

  /// No description provided for @fallCountdown.
  ///
  /// In en, this message translates to:
  /// **'Fall {time}'**
  String fallCountdown(String time);

  /// No description provided for @fieldAllStop.
  ///
  /// In en, this message translates to:
  /// **'Stop vibration requested on all three pad motors.'**
  String get fieldAllStop;

  /// No description provided for @groundUncheckedNote.
  ///
  /// In en, this message translates to:
  /// **'Ground unchecked.'**
  String get groundUncheckedNote;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ko'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ko':
      return AppLocalizationsKo();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
