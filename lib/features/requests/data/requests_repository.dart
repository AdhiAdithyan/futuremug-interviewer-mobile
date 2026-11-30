import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/network/api_client.dart';
import 'package:futuremug_interviewer/core/utils/json_read.dart';
import 'package:futuremug_interviewer/features/interviews/domain/interview.dart';
import 'package:futuremug_interviewer/features/requests/domain/interview_request.dart';

/// Result of a successful accept.
class AcceptResult {
  const AcceptResult({required this.message, this.interview});

  final String message;
  final Interview? interview;
}

/// Interview requests (API v1 §04).
class RequestsRepository {
  RequestsRepository(this._api);

  final ApiClient _api;

  /// Newest first.
  Future<List<InterviewRequest>> list() async {
    final data = await _api.get('/requests');
    return JsonRead.listOfMaps(data['requests'])
        .map(InterviewRequest.fromJson)
        .toList(growable: false);
  }

  /// Throws `ConflictException(already_taken)` once the request is closed.
  Future<InterviewRequest> detail(int id) async {
    final data = await _api.get('/requests/$id');
    return InterviewRequest.fromJson(
      (data['request'] as Map<String, dynamic>?) ?? const {},
    );
  }

  /// [slotStart] must be one of `slots[].start`, copied exactly.
  Future<AcceptResult> accept(int id, {required String slotStart}) async {
    final data = await _api.post(
      '/requests/$id/accept',
      body: {'slot_start': slotStart},
    );
    final interview = data['interview'];
    return AcceptResult(
      message: JsonRead.string(data['message'], 'Interview booked.'),
      interview: interview is Map<String, dynamic>
          ? Interview.fromJson(interview)
          : null,
    );
  }

  Future<void> decline(int id, {String? reason}) async {
    await _api.post(
      '/requests/$id/decline',
      body: {
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
  }
}

final requestsRepositoryProvider = Provider<RequestsRepository>(
  (ref) => RequestsRepository(ref.watch(apiClientProvider)),
);
