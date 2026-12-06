// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get appName => 'Naedim';

  @override
  String get settings => '설정';

  @override
  String get overview => '기기와 기록';

  @override
  String get alerts => '알림';

  @override
  String get alertRange => '알림 거리';

  @override
  String get padStrength => '손잡이 진동 세기';

  @override
  String get gentle => '약하게';

  @override
  String get medium => '보통';

  @override
  String get strong => '강하게';

  @override
  String get stopStrength => '정지 알림은 항상 최대 세기로 요청해요.';

  @override
  String get padRangeCamera => '손잡이 진동 거리 (카메라)';

  @override
  String get padRangeTof => '손잡이 진동 거리 (거리 센서)';

  @override
  String get padRangeNote =>
      '가까운 곳은 진동, 먼 곳은 음성으로 알려요.\n정지와 꺼진 곳은 항상 진동을 요청해요.';

  @override
  String get phoneBackup => '손잡이 대신 휴대전화로 진동';

  @override
  String get voice => '음성';

  @override
  String get spokenAlerts => '음성으로 알림';

  @override
  String get verbosity => '음성 안내 내용';

  @override
  String get brief => '간단히';

  @override
  String get standard => '기본';

  @override
  String get full => '자세히';

  @override
  String get briefNote => '경고와 정지만 알려요.';

  @override
  String get standardNote => '주의도 알리고, 계속되는 경고는 반복해요.';

  @override
  String get fullNote => '주의도 반복하고, 다가오는 것도 알려요.';

  @override
  String get speakingSpeed => '말하기 속도';

  @override
  String get slow => '느리게';

  @override
  String get relaxed => '조금 느리게';

  @override
  String get normal => '보통';

  @override
  String get brisk => '조금 빠르게';

  @override
  String get fast => '빠르게';

  @override
  String get hearSample => '음성 미리 듣기';

  @override
  String get distanceUnit => '거리 단위';

  @override
  String get meters => '미터';

  @override
  String get feet => '피트';

  @override
  String get nameObjectsNote => '이름 안내를 꺼도 장애물로 알려요.';

  @override
  String get emergency => '긴급 도움';

  @override
  String get emergencySettingsNote => 'SOS나 낙상 시 연락할 사람이에요.';

  @override
  String get contactName => '연락할 사람 이름';

  @override
  String get contactPhone => '연락할 전화번호';

  @override
  String get detectDrop => '지팡이가 떨어지면 감지';

  @override
  String get countdown => '연락 전 대기 시간';

  @override
  String get caneSetup => '지팡이 설정';

  @override
  String get useDemo => '체험 지팡이 사용';

  @override
  String get appearance => '화면';

  @override
  String get theme => '화면 모드';

  @override
  String get auto => '기기 설정';

  @override
  String get dark => '어둡게';

  @override
  String get light => '밝게';

  @override
  String get testsDemo => '진동 확인과 테스트';

  @override
  String get yourCaneNote => '카메라 Wi-Fi 이름과 비밀번호를 입력해 주세요.';

  @override
  String get cameraWifiName => '카메라 Wi-Fi 이름';

  @override
  String get cameraWifiPassword => '카메라 Wi-Fi 비밀번호';

  @override
  String get setupCode => '지팡이 설정 코드가 있으면 입력';

  @override
  String get notSaved => '아직 저장하지 않았어요.';

  @override
  String get joinWifiNote => 'Android는 자동으로 연결해요.\niPhone은 Wi-Fi 설정에서 연결해 주세요.';

  @override
  String get saveWifi => '카메라 Wi-Fi 저장';

  @override
  String get sensorRememberFirst => '처음 찾은 근처 센서를 기억해요.';

  @override
  String get sensorRemembered => '센서를 기억했어요. 다른 지팡이는 무시해요.';

  @override
  String get forgetSensor => '센서 기기 연결 해제';

  @override
  String get forgetSensorHint => '다음에 가까이에서 찾은 센서 기기로 바꿔요';

  @override
  String get pauseGuidance => '안내 멈추기';

  @override
  String get startGuidance => '안내 시작하기';

  @override
  String get aroundMe => '주변 듣기';

  @override
  String get aroundMeHint => '지팡이가 감지한 주변 물체를 음성으로 알려요';

  @override
  String get sos => 'SOS';

  @override
  String get sosHint => '5초 뒤 도움을 요청해요';

  @override
  String get caneConnected => '지팡이 연결됨';

  @override
  String get sensorOnly => '거리 센서만 사용';

  @override
  String get cameraOnly => '카메라만 사용';

  @override
  String get connectingCane => '지팡이 연결 중';

  @override
  String get caneDisconnected => '지팡이 연결 끊김';

  @override
  String get demo => 'Demo';

  @override
  String get paused => '안내를 멈췄어요';

  @override
  String get pausedSpoken => '안내를 멈췄어요.';

  @override
  String get pausedNote => '지팡이는 스스로 진동하지 않아요.';

  @override
  String get offlineSpoken => '지팡이 연결이 끊겼어요. 휴대전화에서 경고를 받을 수 없어요.';

  @override
  String get offlineNote => '경고를 받을 수 없어요.\n두 기기가 켜져 있는지 확인해 주세요.';

  @override
  String get clearSensorSpoken => '앞에 감지한 장애물이 없어요. 물체 이름은 안내하지 않아요.';

  @override
  String get clearSpoken => '앞에 감지한 장애물이 없어요.';

  @override
  String get clear => '감지한 장애물이 없어요';

  @override
  String get cameraOnlyNote => '카메라만 사용하고 있어요.\n거리는 대략적이고 꺼진 곳은 감지하지 못해요.';

  @override
  String get stop => '정지';

  @override
  String get aboutPrefix => '약 ';

  @override
  String get activity => '최근 기록';

  @override
  String get show => '기록 보기';

  @override
  String get all => '전체';

  @override
  String get cane => '지팡이';

  @override
  String get emptyActivity => '안내한 알림을 여기서 볼 수 있어요.';

  @override
  String get urgent => '긴급';

  @override
  String get warning => '경고';

  @override
  String get caution => '주의';

  @override
  String get noted => '알림';

  @override
  String get emergencyContact => '긴급 연락처';

  @override
  String get caneDroppedQuestion => '지팡이가\n떨어졌어요\n괜찮으세요?';

  @override
  String get callingHelp => '도움을 요청해요';

  @override
  String get noContactCountdown => '연락처가 없어 잠시 뒤 주변에 요청해요';

  @override
  String get imOkay => '괜찮아요';

  @override
  String get cancelHelpHint => '도움 요청을 취소해요';

  @override
  String get helpRequested => '도움을 요청했어요';

  @override
  String get noContactActive => '연락처가 없어 주변에 도움을 요청해요.';

  @override
  String get endEmergency => '긴급 도움 끝내기';

  @override
  String get emergencyEnded => '긴급 도움을 끝냈어요.';

  @override
  String get welcomeTitle => '더 멀리 살피는 지팡이';

  @override
  String get welcomeOverhead => '머리 높이의 장애물을 알려요';

  @override
  String get welcomeObstacles => '가까운 장애물을 알려요';

  @override
  String get welcomeSweep => '좌우로 크게 휘두르면 더 멀리 살펴요';

  @override
  String get continueAction => '다음';

  @override
  String get padIntro => '손잡이 진동 알아보기';

  @override
  String get padIntroNote => '울리는 쪽이 방향이고, 빠를수록 가까워요.\n3곳이 모두 울리면 멈춰 주세요.';

  @override
  String get connectCane => '지팡이 연결하기';

  @override
  String get connectIntro => '가까이에서 두 기기를 켜 주세요.\n자동으로 연결해요.';

  @override
  String get noBluetooth => '이 기기에서는 Bluetooth를 쓸 수 없어요.';

  @override
  String get demoCane => '체험 지팡이';

  @override
  String get tryWithoutCane => '지팡이 없이 먼저 둘러보기';

  @override
  String get contactTitle => '긴급 연락처';

  @override
  String get contactIntro => 'SOS나 지팡이가 떨어지면 이 사람에게 연락해요.\n나중에 설정에서 추가해도 돼요.';

  @override
  String get finish => '시작하기';

  @override
  String get skipSetup => '설정 건너뛰기';

  @override
  String get back => '이전';

  @override
  String get testPad => '손잡이 진동 확인';

  @override
  String get whatCaneSees => '지팡이가 감지한 내용';

  @override
  String get distanceSensor => '거리 센서';

  @override
  String get ground => '바닥';

  @override
  String get obstacle => '장애물';

  @override
  String get overhead => '머리 위';

  @override
  String get drop => '꺼진 곳';

  @override
  String get noReading => '측정값 없음';

  @override
  String get camera => '카메라';

  @override
  String get noPicture => '영상 없음';

  @override
  String get simulatedCamera => '체험 카메라';

  @override
  String get street => '체험 장소';

  @override
  String get sensorPower => '거리 센서 전원';

  @override
  String get sensorPowerNote => '끄면 카메라만 사용해요.';

  @override
  String get cameraPower => '카메라 전원';

  @override
  String get cameraPowerNote => '끄면 거리 센서만 사용해요.';

  @override
  String get brightSun => '강한 햇빛';

  @override
  String get brightSunNote => '거리 센서 범위를 약 1 m로 줄여요.';

  @override
  String get pickUp => '지팡이 들어 올리기';

  @override
  String get dropCane => '지팡이 떨어뜨리기';

  @override
  String get dropHint => '바닥에 8초간 놓여 있으면 긴급 대기를 시작해요';

  @override
  String get sensorOnlySummary => '거리 센서만 사용하고 있어요.\n물체 이름은 알리지 않고 진동도 꺼져 있어요.';

  @override
  String get cameraOnlySummary => '카메라만 사용하고 있어요.\n거리는 대략적이고 꺼진 곳은 감지하지 못해요.';

  @override
  String get offlineSummary => '안내할 수 없어요.\n지팡이는 스스로 진동하지 않아요.';

  @override
  String get visionFailed => '물체를 알아보지 못해 카메라 알림을 껐어요.';

  @override
  String get visionSlow => '물체 인식이 너무 느려 카메라 알림을 껐어요.';

  @override
  String get padFailedWarning => '손잡이가 응답하지 않아 휴대전화로 알려요.';

  @override
  String get padFaultWarning => '진동 모터 오류로 휴대전화로 알려요.';

  @override
  String get connected => '연결됨';

  @override
  String get connectedNoData => '연결됨, 데이터 없음';

  @override
  String get connecting => '연결 중';

  @override
  String get disconnected => '연결 끊김';

  @override
  String get connect => '연결하기';

  @override
  String get caneBattery => '지팡이 배터리';

  @override
  String get unavailable => '확인할 수 없음';

  @override
  String get charging => '충전 중';

  @override
  String get lowBattery => '배터리 부족';

  @override
  String get padNoAnswer => '손잡이가 응답하지 않아요. 연결을 확인해 주세요.';

  @override
  String get left => '왼쪽';

  @override
  String get middle => '가운데';

  @override
  String get right => '오른쪽';

  @override
  String get allPadHint => '정지 알림을 알아볼 수 있도록 모터 3개를 함께 울려요';

  @override
  String get language => '언어';

  @override
  String get languageNote => '앱 화면과 음성 안내에 사용해요.';

  @override
  String get guidanceStarted => '안내 시작';

  @override
  String get guidancePaused => '안내 멈춤';

  @override
  String get guidanceOn => '안내를 시작해요.';

  @override
  String get guidanceOnStarting => '안내를 시작해요. 카메라가 물체를 알아볼 준비를 하고 있어요.';

  @override
  String get guidanceOnVisionFailed => '안내를 시작해요. 카메라가 물체를 알아보지 못해요.';

  @override
  String get guidanceOnNoCamera => '안내를 시작해요. 카메라 연결이 끊겼어요.';

  @override
  String get guidanceOnNoSensor => '안내를 시작해요. 거리 센서 연결이 끊겼어요.';

  @override
  String get guidanceOnStartingNoSensor =>
      '안내를 시작해요. 카메라를 준비하고 있고, 거리 센서 연결이 끊겼어요.';

  @override
  String get guidanceOnFailedNoSensor =>
      '카메라가 물체를 알아보지 못하고 거리 센서 연결도 끊겼어요. 휴대전화에서 경고를 받을 수 없어요.';

  @override
  String get guidanceOnOffline => '지팡이 연결이 끊겼어요. 두 기기의 전원을 확인해 주세요.';

  @override
  String get guidancePausedSpoken => '안내를 멈췄어요.';

  @override
  String get visionFailedNoSensor => '카메라가 물체를 알아보지 못하고 거리 센서 연결도 끊겼어요.';

  @override
  String get caneNotConnectedSpoken => '지팡이 연결이 끊겼어요.';

  @override
  String get sceneCameraOnly =>
      '카메라가 알아본 물체가 없어요. 카메라만으로는 앞길에 장애물이 없는지 확인할 수 없어요.';

  @override
  String get sceneNothingNear => '바로 앞에 감지한 것이 없어요. 거리 센서는 아래로 꺼진 곳을 확인하지 않아요.';

  @override
  String get nothingDetected => '감지된 장애물 없음';

  @override
  String get nothingInView => '감지된 것 없음';

  @override
  String get sceneClear => '앞에 감지한 장애물이 없어요.';

  @override
  String get visionNotWorking => '카메라가 물체를 알아보지 못해요.';

  @override
  String get cameraNotConnected => '카메라 연결이 끊겼어요.';

  @override
  String get sensorNotConnected => '거리 센서 연결이 끊겼어요.';

  @override
  String get forHelp => '주변 사람';

  @override
  String get fallQuestionSpoken => '지팡이가 떨어졌어요. 괜찮으세요? ';

  @override
  String get possibleFall => '넘어졌을 수 있어요';

  @override
  String get cancelled => '취소했어요.';

  @override
  String get emergencyCancelled => '긴급 도움 취소';

  @override
  String get recognitionBack => '물체 인식이 다시 작동해요.';

  @override
  String get cameraBack => '카메라가 다시 연결됐어요.';

  @override
  String get bothConnected => '두 기기 연결됨';

  @override
  String get recognitionReady => '물체 인식 준비를 마쳤어요.';

  @override
  String get sensorBack => '거리 센서가 다시 연결됐어요.';

  @override
  String get caneConnectedSpoken => '지팡이가 연결됐어요.';

  @override
  String get sensorConnected => '거리 센서 연결됨';

  @override
  String get recognitionStopped => '물체 인식 멈춤';

  @override
  String get cameraLost => '카메라 연결 끊김';

  @override
  String get sensorConnectedVisionFailed => '거리 센서를 연결했어요. 카메라가 물체를 알아보지 못해요.';

  @override
  String get sensorConnectedCameraOffline => '거리 센서를 연결했어요. 카메라는 아직 연결하지 못했어요.';

  @override
  String get recognitionStoppedSensorWorks =>
      '카메라 물체 인식이 멈췄어요. 거리 센서는 계속 작동해요.';

  @override
  String get cameraLostSensorWorks => '카메라 연결이 끊겼어요. 거리 센서는 계속 작동해요.';

  @override
  String get cameraConnected => '카메라 연결됨';

  @override
  String get sensorLost => '거리 센서 연결 끊김';

  @override
  String get recognitionReadySensorOffline =>
      '카메라 물체 인식을 준비했어요. 거리 센서는 아직 연결하지 못했어요.';

  @override
  String get cameraConnectedSensorOffline => '카메라를 연결했어요. 거리 센서는 아직 연결하지 못했어요.';

  @override
  String get sensorLostCameraOnly =>
      '거리 센서 연결이 끊겼어요. 카메라만 사용하며 아래로 꺼진 곳과 넘어짐은 감지할 수 없어요.';

  @override
  String get recognitionStoppedNoWarnings =>
      '카메라 물체 인식이 멈췄어요. 휴대전화에서 경고를 받을 수 없어요.';

  @override
  String get caneDisconnectedEvent => '지팡이 연결 끊김';

  @override
  String get caneDisconnectedNoWarnings => '지팡이 연결이 끊겼어요. 휴대전화에서 경고를 받을 수 없어요.';

  @override
  String get noPad => '손잡이에 진동을 보낼 수 없음';

  @override
  String get noPadSensorOnlyEvent => '진동 없음: 카메라 연결 안 됨';

  @override
  String get phoneVibratesInstead => '휴대전화로 진동을 알림';

  @override
  String get warningsSpokenOnly => '경고는 음성으로만 알림';

  @override
  String get noPadSensorOnly =>
      '손잡이 진동을 사용할 수 없어요. 카메라가 연결되어 있어야 해요. 경고는 음성으로만 알려요.';

  @override
  String get noPadSensorOnlyPhone =>
      '손잡이 진동을 사용할 수 없어요. 카메라가 연결되어 있어야 해요. 대신 휴대전화로 진동을 알려요.';

  @override
  String get helpNeeded => '도와주세요.';

  @override
  String get noContactHelp => '긴급 연락처가 없어요. 도와주세요.';

  @override
  String get fallReason => '지팡이가 떨어져 사용자가 넘어졌을 수 있습니다.';

  @override
  String get manualReason => '사용자가 앱에서 도움을 요청했습니다.';

  @override
  String get contactNotified => '긴급 연락처에 보낼 문자 준비됨';

  @override
  String get noContact => '긴급 연락처 없음';

  @override
  String get contactFailed => '긴급 연락처에 연락할 수 없음';

  @override
  String get padMotorFaultPhone => '손잡이 진동 모터에 문제가 있어요. 대신 휴대전화로 진동을 알려요.';

  @override
  String get padMotorFault => '손잡이 진동 모터에 문제가 있어요.';

  @override
  String get padNoResponsePhone => '손잡이가 응답하지 않아요. 대신 휴대전화로 진동을 알려요.';

  @override
  String get padNoResponse => '손잡이가 응답하지 않아요.';

  @override
  String get fieldInactive => '주변 감지 화면. 안내를 멈췄어요.';

  @override
  String get noData => '데이터 없음';

  @override
  String get onlyGround => '바닥만 감지됨';

  @override
  String get recognitionStarting => '물체 인식 준비 중';

  @override
  String get recognitionTooSlow => '제때 물체를 알아볼 수 없음';

  @override
  String get nothingRecognised => '알아본 물체 없음';

  @override
  String get city => '도심';

  @override
  String get quiet => '한적한 길';

  @override
  String get crossing => '횡단보도';

  @override
  String get cityDescription => '기둥, 보행자, 나뭇가지, 자전거, 주차 차량, 계단';

  @override
  String get quietDescription => '장애물이 거의 없는 조용한 길';

  @override
  String get crossingDescription => '지나가는 차와 버스, 길을 건너는 사람들';

  @override
  String get obstacles => '장애물';

  @override
  String get overheadObstacles => '머리 위 장애물';

  @override
  String get dropOffs => '아래로 꺼진 곳';

  @override
  String get people => '사람';

  @override
  String get vehicles => '자동차, 버스, 트럭';

  @override
  String get cycles => '자전거, 오토바이';

  @override
  String get animals => '동물';

  @override
  String get seating => '벤치, 의자';

  @override
  String get fixtures => '소화전, 표지판, 화분';

  @override
  String get zoneLeft => '왼쪽';

  @override
  String get zoneCenter => '앞쪽';

  @override
  String get zoneRight => '오른쪽';

  @override
  String get ahead => '앞쪽';

  @override
  String get veryClose => '아주 가까이';

  @override
  String get sensorUnit => '거리 센서';

  @override
  String get cameraUnit => '카메라';

  @override
  String watching(String range) {
    return '앞쪽 $range까지 살피고 있어요.';
  }

  @override
  String watchingUnnamed(String range) {
    return '앞쪽 $range까지 살피고 있어요.\n물체 이름은 알리지 않아요.';
  }

  @override
  String opensOverview(String status) {
    return '$status. 기기와 기록을 열어요.';
  }

  @override
  String stepPosition(int index, int total) {
    return '$total단계 중 $index단계';
  }

  @override
  String seconds(int count) {
    return '$count초';
  }

  @override
  String secondsSpoken(int count) {
    return '$count초';
  }

  @override
  String contactingIn(String name) {
    return '잠시 뒤 $name에게 연락해요';
  }

  @override
  String reachingContact(String name) {
    return '$name에게 연락하고 있어요';
  }

  @override
  String messageReady(String name) {
    return '$name에게 보낼 위치 문자를 준비했어요.\n주변에도 도움을 요청하고 있어요.';
  }

  @override
  String couldNotReach(String name) {
    return '$name에게 연락하지 못했어요.\n주변에 도움을 요청하고 있어요.';
  }

  @override
  String decrease(String label) {
    return '$label 줄이기';
  }

  @override
  String increase(String label) {
    return '$label 늘리기';
  }

  @override
  String tapMotor(String label) {
    return '$label 모터를 1번 울려요';
  }

  @override
  String connectUnit(String name) {
    return '$name 연결하기';
  }

  @override
  String countdownStarted(int count) {
    return '$count초 뒤 도움 요청';
  }

  @override
  String emergencyCountdownSpoken(String lead, String name, int count) {
    return '$lead$count초 뒤 $name에게 도움을 요청해요. 취소하려면 괜찮아요를 눌러 주세요.';
  }

  @override
  String contactingNow(String name) {
    return '지금 $name에게 연락해요.';
  }

  @override
  String estimatedDistance(String distance) {
    return '약 $distance';
  }

  @override
  String padDriverFault(String name) {
    return '$name 진동 모터 문제';
  }

  @override
  String padDriverRecovered(String name) {
    return '$name 진동 모터 회복';
  }

  @override
  String padResponding(String name) {
    return '$name 진동 응답 회복';
  }

  @override
  String padBack(String name) {
    return '$name 진동이 다시 작동해요.';
  }

  @override
  String padNotResponding(String name) {
    return '$name 진동 응답 없음';
  }

  @override
  String unitBatteryLow(String name, int percent) {
    return '$name 배터리가 $percent% 남았어요. 충전해 주세요.';
  }

  @override
  String fieldClear(String zone) {
    return '$zone에 감지한 장애물이 없어요.';
  }

  @override
  String fieldHazard(String zone, String name, String distance) {
    return '$zone에 $name, $distance.';
  }

  @override
  String fieldDescription(String description) {
    return '주변 감지 화면. $description';
  }

  @override
  String sensorDescription(String sensor, String camera) {
    return '거리 센서: $sensor. 카메라: $camera.';
  }

  @override
  String sensorZones(int obstacles, int drops) {
    return '장애물 $obstacles구역, 아래로 꺼진 곳 $drops구역';
  }

  @override
  String get sampleAlert => '앞쪽에 사람.';

  @override
  String get person => '사람';

  @override
  String get bicycle => '자전거';

  @override
  String get motorcycle => '오토바이';

  @override
  String get car => '자동차';

  @override
  String get bus => '버스';

  @override
  String get truck => '트럭';

  @override
  String get dog => '개';

  @override
  String get cat => '고양이';

  @override
  String get bench => '벤치';

  @override
  String get chair => '의자';

  @override
  String get couch => '소파';

  @override
  String get fireHydrant => '소화전';

  @override
  String get parkingMeter => '주차 요금기';

  @override
  String get pottedPlant => '화분';

  @override
  String get obstacleNoun => '장애물';

  @override
  String get overheadNoun => '머리 위 장애물';

  @override
  String get dropOffNoun => '아래로 꺼진 곳';

  @override
  String get pole => '기둥';

  @override
  String get branch => '나뭇가지';

  @override
  String get barricade => '바리케이드';

  @override
  String get bollard => '볼라드';

  @override
  String get cart => '손수레';

  @override
  String get kiosk => '키오스크';

  @override
  String get signBoard => '입간판';

  @override
  String get utilityBox => '분전함';

  @override
  String get scooter => '킥보드';

  @override
  String get busStop => '버스 정류장';

  @override
  String get stroller => '유모차';

  @override
  String get table => '탁자';

  @override
  String get trafficLight => '신호등';

  @override
  String get signalBox => '신호 제어기';

  @override
  String get trafficSign => '교통 표지판';

  @override
  String get tree => '나무';

  @override
  String get wheelchair => '휠체어';

  @override
  String get shelf => '선반';

  @override
  String get trashBin => '쓰레기통';

  @override
  String get bag => '가방';

  @override
  String get box => '상자';

  @override
  String get door => '문';

  @override
  String get printer => '프린터';

  @override
  String get bed => '침대';

  @override
  String get whiteboard => '화이트보드';

  @override
  String get oneMeter => '1미터';

  @override
  String get approaching => ', 다가오고 있어요';

  @override
  String metersSpoken(String value) {
    return '$value미터';
  }

  @override
  String feetSpoken(int value) {
    return '$value피트';
  }

  @override
  String hazardHeadline(String name, String zone) {
    return '$zone에 $name';
  }

  @override
  String stopSpoken(String headline) {
    return '멈춰 주세요. $headline.';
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
  String get danger => '위험';

  @override
  String get pickedUpCancelled => '지팡이를 들어 올렸어요. 도움 요청을 취소했어요.';

  @override
  String get languageKorean => '한국어';

  @override
  String get languageEnglish => 'English';

  @override
  String get wordmark => 'Naedim';

  @override
  String get connectionProblem => '연결에 문제가 있어요. 전원과 설정을 확인해 주세요.';

  @override
  String get pairingBoth => '카메라 Wi-Fi 이름과 비밀번호를 입력해 주세요.';

  @override
  String get pairingName => '카메라 Wi-Fi 이름을 입력해 주세요.';

  @override
  String get pairingNameLong => 'Wi-Fi 이름이 너무 길어요. 기기에 설정한 이름을 확인해 주세요.';

  @override
  String get pairingPasswordCharacters => '비밀번호는 영문, 숫자, 공백, 기호만 사용할 수 있어요.';

  @override
  String get pairingPasswordLength => '비밀번호는 12~63자여야 해요.';

  @override
  String get bluetoothPermission => '시스템 설정에서 Bluetooth 권한을 허용해 주세요.';

  @override
  String get bluetoothOff => '연결하려면 Bluetooth를 켜 주세요.';

  @override
  String get bluetoothUnsupported => '이 휴대전화는 지팡이 연결에 필요한 Bluetooth를 지원하지 않아요.';

  @override
  String get bluetoothNotReady => 'Bluetooth를 아직 준비하고 있어요. 잠시 기다려 주세요.';

  @override
  String get bluetoothRetry => 'Bluetooth 연결에 문제가 있어 다시 시도하고 있어요.';

  @override
  String get sensorNotFound => '거리 센서를 찾지 못했어요. 전원과 거리를 확인해 주세요.';

  @override
  String get boundSensorNotFound => '기억한 센서를 찾지 못했어요. 전원을 확인하거나 설정에서 해제해 주세요.';

  @override
  String get linkDisconnected => '연결이 끊겼어요. 다시 연결하고 있어요.';

  @override
  String get sensorVersionMissing =>
      '센서 버전을 확인할 수 없어요. 다시 켜거나 지팡이와 앱을 업데이트해 주세요.';

  @override
  String get sensorVersionMismatch => '센서 버전이 맞지 않아요. 지팡이와 앱을 함께 업데이트해 주세요.';

  @override
  String get cameraVersionMissing =>
      '카메라 버전을 확인할 수 없어요. 다시 켜거나 지팡이와 앱을 업데이트해 주세요.';

  @override
  String get cameraNotAnswering => '카메라가 응답하지 않아요. 전원을 확인해 주세요.';

  @override
  String get cameraNotReachable => '카메라에 연결할 수 없어요. 전원과 Wi-Fi를 확인해 주세요.';

  @override
  String get cameraRetry => '카메라 연결에 문제가 있어 다시 시도하고 있어요.';

  @override
  String get cameraVersionMismatch => '카메라 버전이 맞지 않아요. 지팡이와 앱을 함께 업데이트해 주세요.';

  @override
  String get cameraNotSetup => '카메라를 아직 설정하지 않았어요. 설정에서 Wi-Fi를 입력해 주세요.';

  @override
  String get cameraWifiNotFound => '카메라 Wi-Fi를 찾지 못했어요. 전원과 설정을 확인해 주세요.';

  @override
  String get cameraWifiFailed =>
      '카메라 Wi-Fi에 연결할 수 없어요. 설정에서 이름과 비밀번호를 확인해 주세요.';

  @override
  String get serviceTitle => 'Naedim이 작동 중이에요';

  @override
  String get serviceText => '보행 안내나 긴급 도움을 사용하고 있어요. 앱에서 확인해 주세요.';

  @override
  String get serviceChannel => '보행 안내';

  @override
  String get serviceChannelDescription => '보행 안내를 사용할 때 알려요.';

  @override
  String get locationUnavailable => '현재 위치를 확인하지 못했습니다.';

  @override
  String automaticMessage(String reason, String location) {
    return 'Naedim에서 자동으로 보낸 문자입니다. $reason $location';
  }

  @override
  String currentLocation(String link) {
    return '현재 위치: $link';
  }

  @override
  String lastLocation(String age, String link) {
    return '$age 전 마지막으로 확인한 위치: $link';
  }

  @override
  String minutes(int count) {
    return '$count분';
  }

  @override
  String hours(int count) {
    return '$count시간';
  }

  @override
  String get lookingAhead => '앞을 살펴볼게요.';

  @override
  String get lookAheadNothing => '더 먼 곳에서 알아본 물체가 없어요.';

  @override
  String get lookAheadGroundLevel => '가까운 바닥은 평평해요.';

  @override
  String get lookAheadGroundUnknown => '가까운 바닥은 확인하지 못했어요.';

  @override
  String get lookAheadNoCamera => '카메라가 작동하지 않아 먼 곳은 확인하지 못했어요.';

  @override
  String get lookAheadCaveat => '카메라는 연석, 계단, 기둥을 감지하지 못해요.';

  @override
  String get lookAheadEvent => '앞을 살펴봄';

  @override
  String get lookAheadSetting => '크게 휘두르면 앞을 살펴보기';

  @override
  String get lookAheadNote => '더 먼 앞쪽을 알려줘요.';

  @override
  String get sweepCalibration => '휘두르기 보정';

  @override
  String get sweepCalibrationNote => '평소와 큰 휘두르기 폭을 배워요.\n안전한 곳에서 진행해 주세요.';

  @override
  String get startCalibration => '보정 시작';

  @override
  String get forgetCalibration => '보정 지우기';

  @override
  String get calibrationNone => '아직 보정하지 않았어요.\n걸으면서 평소 폭을 배워요.';

  @override
  String calibrationSaved(int usual, int wide) {
    return '평소 $usual°, 크게 휘두를 때 $wide°예요.';
  }

  @override
  String calibrationUsualStatus(int count) {
    return '평소처럼 휘둘러 주세요. ($count번 남음)';
  }

  @override
  String calibrationWideStatus(int count) {
    return '망설일 때처럼 크게 휘둘러 주세요. ($count번 남음)';
  }

  @override
  String get calibrationUsualSpoken => '걸으면서 평소처럼 지팡이를 휘둘러 주세요.';

  @override
  String get calibrationWideSpoken => '이제 앞에 무엇이 있는지 모를 때처럼 크게 휘둘러 주세요.';

  @override
  String calibrationDoneSpoken(int usual, int wide) {
    return '보정을 저장했어요. 평소 $usual도, 크게 휘두를 때 $wide도예요.';
  }

  @override
  String get calibrationTooFewSpoken =>
      '보정을 멈췄어요. 규칙적으로 휘두르는 동작을 찾지 못했어요. 센서 연결을 확인하고 다시 시도해 주세요.';

  @override
  String get calibrationNotWiderSpoken =>
      '보정을 멈췄어요. 크게 휘두른 폭이 평소와 비슷해요. 더 크게 휘둘러 다시 시도해 주세요.';

  @override
  String get calibrationCancelledSpoken => '보정을 취소했어요.';

  @override
  String get calibrationNeedsSensor => '보정하려면 센서 기기를 연결해 주세요.';

  @override
  String get caneMotion => '지팡이 움직임';

  @override
  String get motionUnknown => '움직임 알 수 없음';

  @override
  String get motionStationary => '가만히 있음';

  @override
  String get motionMoving => '움직임';

  @override
  String get motionSweeping => '휘두르는 중';

  @override
  String get motionWideSweeping => '넓게 휘두르는 중';

  @override
  String get motionLookingAhead => '앞을 살펴보는 중';

  @override
  String get sweepWidth => '휘두르는 폭';

  @override
  String get sweepBaseline => '기준';

  @override
  String get sweepWideThreshold => '넓은 폭 기준값';

  @override
  String get sweepHeading => '방향';

  @override
  String get sweepGyro => '회전 속도';

  @override
  String get sweepOffset => '휘두르기 오프셋';

  @override
  String get sweepLastStroke => '마지막 휘두르기';

  @override
  String get strokeValid => '유효';

  @override
  String get strokeInvalid => '무효';

  @override
  String get imuSamples => 'IMU 샘플';

  @override
  String get imuGaps => 'IMU 끊김';

  @override
  String get sweepWide => '크게 휘두르기';

  @override
  String get sweepWideNote => '크게 휘두르기를 흉내 내어 앞을 살펴봐요.';

  @override
  String get testBed => '휴대전화 테스트';

  @override
  String get testBedNote => '설정을 바꾸면 안내가 멈춰요.\n기준값은 실제 기기 측정 전까지 임시값이에요.';

  @override
  String get inferenceTime => '최근 추론';

  @override
  String get inferenceError => '추론 오류';

  @override
  String get runBenchmark => '선택한 모델 벤치마크';

  @override
  String get benchmarkRunning => '벤치마크 실행 중…';

  @override
  String get copyReport => '벤치마크 보고서 복사';

  @override
  String get cameraSource => '카메라 입력';

  @override
  String get espCamera => 'ESP32-CAM';

  @override
  String get phoneCamera => '휴대전화 카메라';

  @override
  String get phoneCameraError => '카메라 오류가 생겼어요. 카메라 입력을 다시 선택해 주세요.';

  @override
  String get lookAheadAction => '앞쪽 살펴보기';

  @override
  String get lookAheadManualNote => '지팡이를 정면으로 향해 주세요. 왼쪽과 오른쪽은 카메라 기준이에요.';

  @override
  String get lookAheadUnavailable =>
      '앞쪽 살펴보기를 쓸 수 없어요. 안내, 음성(기본이나 자세히), 앞쪽 살펴보기를 켜고 8초 뒤에 다시 요청해 주세요.';

  @override
  String get lookAheadDetailUnavailable =>
      '상세 사진을 확인하지 못했어요. 더 먼 곳은 확인되지 않았어요.';

  @override
  String get lookAheadUnavailableEvent => '먼 곳을 확인하지 못함';

  @override
  String fieldUnknown(String zone) {
    return '$zone: 인식된 장애물은 없고, 바닥은 확인하지 못했어요.';
  }

  @override
  String get notSet => '설정 안 됨';

  @override
  String get voiceOff => '음성 안내 끔';

  @override
  String get nameObjectsShort => '물체 이름 안내';

  @override
  String namedCount(int on, int total) {
    return '$total개 중 $on개';
  }

  @override
  String get settingsGroupGuidance => '안내';

  @override
  String get settingsGroupSafety => '안전과 지팡이';

  @override
  String fallCountdown(String time) {
    return '낙상 $time';
  }

  @override
  String get fieldAllStop => '손잡이 모터 3곳 모두에 정지 진동을 요청하고 있어요.';

  @override
  String get groundUncheckedNote => '가까운 바닥은 확인하지 못했어요.';
}
