import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:futuremug_interviewer/core/network/api_client.dart';
import 'package:futuremug_interviewer/features/notifications/data/notifications_repository.dart';
import 'package:futuremug_interviewer/core/utils/search_helper.dart';
import 'package:futuremug_interviewer/features/interviews/domain/interview.dart';
import 'package:futuremug_interviewer/features/notifications/domain/app_notification.dart';
import 'package:futuremug_interviewer/features/requests/application/requests_controller.dart';
import 'package:futuremug_interviewer/features/requests/domain/interview_request.dart';

// Example from Panel App API v1 §04.
final _requestJson = {
  'request_id': 41,
  'request_type': 'open',
  'tier': 'primary',
  'received_at': '2026-11-26T10:53:20+05:30',
  'interview_id': 101,
  'job_title': 'Java Developer',
  'candidate_name': 'Ravi Kumar',
  'interview_level': 1,
  'total_levels': 2,
  'experience': '3-6 years',
  'candidate_experience': '4 years',
  'panel_amount': 750,
  'duration_minutes': 60,
  'jd_url': 'https://newdev.futuremug.com/job/x',
  'slots': [
    {
      'start': '2026-11-27T15:00:00+05:30',
      'end': '2026-11-27T16:00:00+05:30',
      'available': false,
      'clash': 'You have an interview at 03:00 PM - 04:00 PM',
    },
    {
      'start': '2026-11-27T17:00:00+05:30',
      'end': '2026-11-27T18:00:00+05:30',
      'available': true,
      'clash': null,
    },
  ],
  'comments_to_interviewer': 'Focus on Spring',
  'interviewer_instructions': 'Ask 2 coding questions',
  'briefing_video_url': null,
  'reference_url': null,
  'declined': false,
};

void main() {
  test('parses a request with slot availability', () {
    final r = InterviewRequest.fromJson(_requestJson);
    expect(r.requestId, 41);
    expect(r.requestType, RequestType.open);
    expect(r.levelLabel, 'Level 1 of 2');
    expect(r.slots, hasLength(2));
    expect(r.slots.first.isSelectable, isFalse);
    expect(r.slots.first.clash, contains('03:00 PM'));
    // slot_start must be sent back exactly as received.
    expect(r.slots.last.startRaw, '2026-11-27T17:00:00+05:30');
    expect(r.hasBriefing, isTrue);
  });

  test('list slots without "available" are selectable', () {
    final slot = RequestSlot.fromJson({
      'start': '2026-11-27T17:00:00+05:30',
      'end': '2026-11-27T18:00:00+05:30',
    });
    expect(slot.available, isNull);
    expect(slot.isSelectable, isTrue);
  });

  test('parses the interview object and status codes', () {
    final i = Interview.fromJson({
      'interview_id': 101,
      'status': 'RS1',
      'status_label': 'Rescheduled',
      'job_title': 'Java Developer',
      'candidate_name': 'Ravi Kumar',
      'start': '2026-11-27T17:00:00+05:30',
      'end': '2026-11-27T18:00:00+05:30',
      'panel_amount': 750,
      'join_url': null,
      'confirmation': 'unavailable',
      'can_confirm': true,
    });
    expect(i.status, InterviewStatus.rescheduled);
    expect(i.confirmation, AttendanceAnswer.unavailable);
    expect(i.joinUrl, isNull);
    expect(i.canConfirm, isTrue);
  });

  test('notification reads ids from data when top-level is absent', () {
    final n = AppNotification.fromJson({
      'id': 318,
      'type': 'new_request',
      'title': 'New interview request',
      'body': 'Java Developer',
      'data': {'type': 'new_request', 'request_id': 41, 'interview_id': 101},
      'created_at': '2026-11-26T10:53:20+05:30',
      'read': false,
    });
    expect(n.type, NotificationType.newRequest);
    expect(n.requestId, 41);
    expect(n.interviewId, 101);
  });

  test('search is case-insensitive and matches every word', () {
    expect(
      SearchHelper.matches('java RAVI', ['Java Developer', 'Ravi Kumar']),
      isTrue,
    );
    expect(SearchHelper.matches('android', ['Java Developer']), isFalse);
    expect(SearchHelper.matches('  ', ['x']), isTrue);
  });

  test('RequestQuery filters and sorts', () {
    final a = InterviewRequest.fromJson(_requestJson);
    final b = InterviewRequest.fromJson({
      ..._requestJson,
      'request_id': 43,
      'request_type': 'reschedule',
      'job_title': 'Data Analyst',
      'panel_amount': 900,
    });
    expect(const RequestQuery(type: RequestType.reschedule).apply([a, b]), [b]);
    expect(
      const RequestQuery(
        sort: RequestSort.highestAmount,
      ).apply([a, b]).first.requestId,
      43,
    );
    expect(const RequestQuery(search: 'java').apply([a, b]), [a]);
  });

  test('reads candidate_experience, and tolerates its absence', () {
    expect(
      InterviewRequest.fromJson(_requestJson).candidateExperience,
      '4 years',
    );
    expect(
      InterviewRequest.fromJson(
        {..._requestJson}..remove('candidate_experience'),
      ).candidateExperience,
      isNull,
    );
  });

  test('notifications page 2 sends the before query parameter', () async {
    final queries = <Map<String, dynamic>>[];
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            queries.add(Map.of(options.queryParameters));
            handler.resolve(
              Response<dynamic>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'ok': true,
                  'data': {'notifications': <dynamic>[], 'has_more': false},
                },
              ),
            );
          },
        ),
      );
    final repo = NotificationsRepository(ApiClient(dio));

    await repo.list();
    await repo.list(beforeId: 77);

    expect(queries[0].containsKey('before'), isFalse);
    expect(queries[1]['before'], 77);
    expect(queries[1].containsKey('before_id'), isFalse);
  });
}
