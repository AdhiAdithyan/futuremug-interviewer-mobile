import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/network/api_client.dart';
import 'package:futuremug_interviewer/core/utils/json_read.dart';
import 'package:futuremug_interviewer/features/interviews/domain/interview.dart';

/// My interviews and attendance confirmation (API v1 §05).
class InterviewsRepository {
  InterviewsRepository(this._api);

  final ApiClient _api;

  /// 20 per page.
  Future<InterviewPage> list({
    InterviewFilter filter = InterviewFilter.upcoming,
    int page = 1,
  }) async {
    final data = await _api.get(
      '/interviews',
      query: {'filter': filter.name, 'page': page},
    );
    return InterviewPage(
      interviews: JsonRead.listOfMaps(
        data['interviews'],
      ).map(Interview.fromJson).toList(growable: false),
      hasMore: JsonRead.boolean(data['has_more']),
      page: JsonRead.intOr(data['page'], page),
      filter: InterviewFilter.values.firstWhere(
        (f) => f.name == data['filter'],
        orElse: () => filter,
      ),
    );
  }

  Future<Interview> detail(int id) async {
    final data = await _api.get('/interviews/$id');
    return Interview.fromJson(
      (data['interview'] as Map<String, dynamic>?) ?? const {},
    );
  }

  /// Returns the server's message. The panel can change the answer later.
  Future<String> respond(
    int id, {
    required AttendanceAnswer answer,
    String? reason,
  }) async {
    final data = await _api.post(
      '/interviews/$id/confirm',
      body: {
        'response': answer.apiValue,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
    return JsonRead.string(
      data['message'],
      answer == AttendanceAnswer.confirmed
          ? 'Attendance confirmed.'
          : 'Thanks, the coordinator has been told.',
    );
  }
}

final interviewsRepositoryProvider = Provider<InterviewsRepository>(
  (ref) => InterviewsRepository(ref.watch(apiClientProvider)),
);
