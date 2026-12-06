import 'hazard.dart';
import 'settings.dart';

enum EventType { hazard, system, emergency }

class CaneEvent {
  const CaneEvent({
    required this.at,
    required this.type,
    required this.severity,
    required this.title,
    this.detail,
    this.zone,
    this.kind,
    this.translateTitle,
    this.translateDetail,
  });

  final String Function(AppLanguage)? translateTitle;
  final String? Function(AppLanguage)? translateDetail;

  String titleFor(AppLanguage language) =>
      translateTitle?.call(language) ?? title;
  String? detailFor(AppLanguage language) =>
      translateDetail?.call(language) ?? detail;

  final DateTime at;
  final EventType type;
  final Severity severity;
  final String title;
  final String? detail;
  final Zone? zone;
  final HazardKind? kind;
}

enum GuidanceMode { full, sensorOnly, cameraOnly, offline }

enum EmergencyReason { possibleFall, manual }

sealed class EmergencyState {
  const EmergencyState();
}

class NoEmergency extends EmergencyState {
  const NoEmergency();
}

class EmergencyCountdown extends EmergencyState {
  const EmergencyCountdown(this.reason, this.remainingS, this.totalS);
  final EmergencyReason reason;
  final int remainingS;
  final int totalS;
}

class EmergencyActive extends EmergencyState {
  const EmergencyActive(this.reason, {this.contacted, this.contactName = ''});
  final EmergencyReason reason;

  final bool? contacted;
  final String contactName;
}
