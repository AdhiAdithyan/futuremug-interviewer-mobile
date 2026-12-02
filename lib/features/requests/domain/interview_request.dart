import 'package:futuremug_interviewer/core/utils/json_read.dart';

/// One offered time. In the list, [available] and [clash] are absent (null);
/// the detail call fills them.
class RequestSlot {
  const RequestSlot({
    required this.startRaw,
    required this.start,
    required this.end,
    this.available,
    this.clash,
  });

  factory RequestSlot.fromJson(Map<String, dynamic> json) {
    final raw = JsonRead.string(json['start']);
    return RequestSlot(
      startRaw: raw,
      start: DateTime.parse(raw),
      end: JsonRead.dateOrNull(json['end']) ?? DateTime.parse(raw),
      available: json.containsKey('available')
          ? JsonRead.boolean(json['available'])
          : null,
      clash: JsonRead.stringOrNull(json['clash']),
    );
  }

  /// Sent back unchanged as `slot_start` when accepting.
  final String startRaw;
  final DateTime start;
  final DateTime end;
  final bool? available;
  final String? clash;

  bool get isSelectable => available ?? true;
}

enum RequestType {
  open,
  reschedule;

  static RequestType parse(Object? v) =>
      v == 'reschedule' ? RequestType.reschedule : RequestType.open;

  String get label => this == open ? 'New' : 'Rescheduled';
}

enum PanelTier {
  primary,
  secondary;

  static PanelTier parse(Object? v) =>
      v == 'secondary' ? PanelTier.secondary : PanelTier.primary;

  String get label => this == primary ? 'Primary' : 'Secondary';
}

/// An interview request offered to this panel (`GET /requests` and
/// `GET /requests/{id}`). Briefing fields are only filled by the detail call.
class InterviewRequest {
  const InterviewRequest({
    required this.requestId,
    required this.interviewId,
    required this.requestType,
    required this.tier,
    required this.receivedAt,
    required this.jobTitle,
    required this.candidateName,
    required this.interviewLevel,
    required this.totalLevels,
    required this.experience,
    this.candidateExperience,
    required this.panelAmount,
    required this.durationMinutes,
    required this.slots,
    this.jdUrl,
    this.commentsToInterviewer,
    this.interviewerInstructions,
    this.briefingVideoUrl,
    this.referenceUrl,
    this.declined = false,
  });

  factory InterviewRequest.fromJson(Map<String, dynamic> json) =>
      InterviewRequest(
        requestId: JsonRead.intOr(json['request_id']),
        interviewId: JsonRead.intOr(json['interview_id']),
        requestType: RequestType.parse(json['request_type']),
        tier: PanelTier.parse(json['tier']),
        receivedAt: JsonRead.dateOrNull(json['received_at']),
        jobTitle: JsonRead.string(json['job_title'], 'Interview'),
        candidateName: JsonRead.string(json['candidate_name']),
        interviewLevel: JsonRead.intOrNull(json['interview_level']),
        totalLevels: JsonRead.intOrNull(json['total_levels']),
        experience: JsonRead.stringOrNull(json['experience']),
        candidateExperience: JsonRead.stringOrNull(
          json['candidate_experience'],
        ),
        panelAmount: JsonRead.doubleOrNull(json['panel_amount']),
        durationMinutes: JsonRead.intOrNull(json['duration_minutes']),
        jdUrl: JsonRead.stringOrNull(json['jd_url']),
        slots: JsonRead.listOfMaps(
          json['slots'],
        ).map(RequestSlot.fromJson).toList(growable: false),
        commentsToInterviewer: JsonRead.stringOrNull(
          json['comments_to_interviewer'],
        ),
        interviewerInstructions: JsonRead.stringOrNull(
          json['interviewer_instructions'],
        ),
        briefingVideoUrl: JsonRead.stringOrNull(json['briefing_video_url']),
        referenceUrl: JsonRead.stringOrNull(json['reference_url']),
        declined: JsonRead.boolean(json['declined']),
      );

  final int requestId;
  final int interviewId;
  final RequestType requestType;
  final PanelTier tier;
  final DateTime? receivedAt;
  final String jobTitle;
  final String candidateName;
  final int? interviewLevel;
  final int? totalLevels;
  final String? experience;

  /// The candidate's own experience (`candidate_experience`, API v1.2);
  /// [experience] is the range the job asks for.
  final String? candidateExperience;
  final double? panelAmount;
  final int? durationMinutes;
  final String? jdUrl;
  final List<RequestSlot> slots;
  final String? commentsToInterviewer;
  final String? interviewerInstructions;
  final String? briefingVideoUrl;
  final String? referenceUrl;
  final bool declined;

  String? get levelLabel {
    if (interviewLevel == null) return null;
    return totalLevels == null
        ? 'Level $interviewLevel'
        : 'Level $interviewLevel of $totalLevels';
  }

  DateTime? get earliestSlot => slots.isEmpty
      ? null
      : slots.map((s) => s.start).reduce((a, b) => a.isBefore(b) ? a : b);

  bool get hasBriefing =>
      commentsToInterviewer != null ||
      interviewerInstructions != null ||
      briefingVideoUrl != null ||
      referenceUrl != null;
}
