import 'package:futuremug_interviewer/core/utils/json_read.dart';

/// `status`: S scheduled, RS1/RS2 rescheduled, C completed, CA cancelled.
enum InterviewStatus {
  scheduled,
  rescheduled,
  completed,
  cancelled,
  unknown;

  static InterviewStatus parse(Object? v) => switch (v) {
    'S' => scheduled,
    'RS1' || 'RS2' => rescheduled,
    'C' => completed,
    'CA' => cancelled,
    _ => unknown,
  };
}

/// `confirmation`: null until the panel answers.
enum AttendanceAnswer {
  confirmed,
  unavailable;

  static AttendanceAnswer? parse(Object? v) => switch (v) {
    'confirmed' => confirmed,
    'unavailable' => unavailable,
    _ => null,
  };

  String get apiValue => name;
}

/// `filter` for `GET /interviews`.
enum InterviewFilter {
  upcoming('Upcoming'),
  today('Today'),
  completed('Completed');

  const InterviewFilter(this.label);
  final String label;
}

/// The interview object (API v1 §05). Briefing fields only in detail.
class Interview {
  const Interview({
    required this.interviewId,
    required this.status,
    required this.statusLabel,
    required this.jobTitle,
    required this.candidateName,
    required this.start,
    required this.end,
    required this.canConfirm,
    this.interviewLevel,
    this.panelAmount,
    this.joinUrl,
    this.jdUrl,
    this.confirmation,
    this.commentsToInterviewer,
    this.interviewerInstructions,
    this.briefingVideoUrl,
    this.referenceUrl,
  });

  factory Interview.fromJson(Map<String, dynamic> json) => Interview(
    interviewId: JsonRead.intOr(json['interview_id']),
    status: InterviewStatus.parse(json['status']),
    statusLabel: JsonRead.string(json['status_label'], 'Scheduled'),
    jobTitle: JsonRead.string(json['job_title'], 'Interview'),
    candidateName: JsonRead.string(json['candidate_name']),
    interviewLevel: JsonRead.intOrNull(json['interview_level']),
    start: JsonRead.dateOrNull(json['start']),
    end: JsonRead.dateOrNull(json['end']),
    panelAmount: JsonRead.doubleOrNull(json['panel_amount']),
    joinUrl: JsonRead.stringOrNull(json['join_url']),
    jdUrl: JsonRead.stringOrNull(json['jd_url']),
    confirmation: AttendanceAnswer.parse(json['confirmation']),
    canConfirm: JsonRead.boolean(json['can_confirm']),
    commentsToInterviewer: JsonRead.stringOrNull(
      json['comments_to_interviewer'],
    ),
    interviewerInstructions: JsonRead.stringOrNull(
      json['interviewer_instructions'],
    ),
    briefingVideoUrl: JsonRead.stringOrNull(json['briefing_video_url']),
    referenceUrl: JsonRead.stringOrNull(json['reference_url']),
  );

  final int interviewId;
  final InterviewStatus status;

  /// Use this for display.
  final String statusLabel;
  final String jobTitle;
  final String candidateName;
  final int? interviewLevel;
  final DateTime? start;
  final DateTime? end;
  final double? panelAmount;

  /// Null unless the interview is scheduled. Open in the system browser.
  final String? joinUrl;
  final String? jdUrl;
  final AttendanceAnswer? confirmation;

  /// Show Confirm / Can't join while true (until 15 min after start).
  final bool canConfirm;
  final String? commentsToInterviewer;
  final String? interviewerInstructions;
  final String? briefingVideoUrl;
  final String? referenceUrl;

  bool get hasBriefing =>
      commentsToInterviewer != null ||
      interviewerInstructions != null ||
      briefingVideoUrl != null ||
      referenceUrl != null;
}

/// One page of `GET /interviews`.
class InterviewPage {
  const InterviewPage({
    required this.interviews,
    required this.hasMore,
    required this.page,
    required this.filter,
  });

  final List<Interview> interviews;
  final bool hasMore;
  final int page;

  /// The filter the server answered for (echoed in the response).
  final InterviewFilter filter;
}
