import 'package:dio/dio.dart';

/// In-app fake of Panel App API v1, used when `APP_ENV=mock`.
/// Keeps state in memory until the app restarts.
///
/// Try-outs:
/// * password `wrong` → 401 invalid_credentials
/// * accepting request #42 → 409 already_taken
/// * slot marked unavailable → greyed out with a clash message
class MockApiInterceptor extends Interceptor {
  MockApiInterceptor({this.latency = const Duration(milliseconds: 500)}) {
    _seed();
  }

  final Duration latency;

  int _tokenCounter = 0;
  bool _pushEnabled = true;
  final List<Map<String, dynamic>> _requests = [];
  final List<Map<String, dynamic>> _interviews = [];
  final List<Map<String, dynamic>> _notifications = [];

  static const _panel = {
    'interviewer_id': 11,
    'name': 'Anil Kumar',
    'nickname': 'Anil',
    'email': 'panel@example.com',
    'whatsapp': '9876543210',
    'verified': true,
  };

  // ---------------------------------------------------------------- routing

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);

    final path = options.path.replaceAll(RegExp(r'/+$'), '');
    final method = options.method.toUpperCase();
    final body = options.data is Map ? options.data as Map : const {};
    final query = options.queryParameters;

    try {
      final result = _route(method, path, body, query, options);
      handler.resolve(
        Response<dynamic>(
          requestOptions: options,
          statusCode: 200,
          data: {'ok': true, 'data': result},
        ),
      );
    } on _MockError catch (e) {
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          response: Response<dynamic>(
            requestOptions: options,
            statusCode: e.status,
            data: {
              'ok': false,
              'error': {'code': e.code, 'message': e.message},
            },
          ),
        ),
        true,
      );
    }
  }

  Map<String, dynamic> _route(
    String method,
    String path,
    Map<dynamic, dynamic> body,
    Map<String, dynamic> query,
    RequestOptions options,
  ) {
    if (method == 'GET' && path == '/app-version') {
      return {
        'min_version': '1.0.0',
        'latest_version': '1.0.0',
        'force_update': false,
        'update_available': false,
        'store_url': null,
      };
    }
    if (method == 'POST' && path == '/auth/login') return _login(body);
    if (method == 'POST' && path == '/auth/refresh') return _tokens();

    _requireToken(options);

    if (method == 'POST' && path == '/auth/logout') {
      return {'logged_out': true};
    }
    if (method == 'GET' && path == '/me') {
      return {
        'panel': _panel,
        'open_requests': _requests.length,
        'unread_notifications': _notifications
            .where((n) => n['read'] != true)
            .length,
        'push_enabled': _pushEnabled,
      };
    }
    if (path == '/devices/push-token') {
      _pushEnabled = method == 'POST';
      return {'push_enabled': _pushEnabled};
    }
    if (method == 'GET' && path == '/requests') {
      return {
        'requests': [for (final r in _requests) _listShape(r)],
      };
    }

    final requestMatch = RegExp(
      r'^/requests/(\d+)(/accept|/decline)?$',
    ).firstMatch(path);
    if (requestMatch != null) {
      final id = int.parse(requestMatch.group(1)!);
      final action = requestMatch.group(2);
      if (action == null && method == 'GET') {
        return {'request': _findRequest(id)};
      }
      if (action == '/accept' && method == 'POST') return _accept(id, body);
      if (action == '/decline' && method == 'POST') {
        _findRequest(id);
        _requests.removeWhere((r) => r['request_id'] == id);
        return {'declined': true};
      }
    }

    if (method == 'GET' && path == '/interviews') return _interviewList(query);

    final interviewMatch = RegExp(
      r'^/interviews/(\d+)(/confirm)?$',
    ).firstMatch(path);
    if (interviewMatch != null) {
      final id = int.parse(interviewMatch.group(1)!);
      final interview = _findInterview(id);
      if (interviewMatch.group(2) == null && method == 'GET') {
        return {'interview': interview};
      }
      if (method == 'POST') {
        final response = body['response'];
        if (response != 'confirmed' && response != 'unavailable') {
          throw const _MockError(422, 'validation', 'Choose an answer.');
        }
        if (interview['can_confirm'] != true) {
          throw const _MockError(
            409,
            'too_late',
            'This interview has already started.',
          );
        }
        interview['confirmation'] = response;
        return {
          'confirmation': response,
          'message': response == 'confirmed'
              ? 'Thanks, your attendance is confirmed.'
              : 'Thanks for letting us know. The coordinator will arrange another panel.',
        };
      }
    }

    if (method == 'GET' && path == '/notifications') {
      final limit = int.tryParse('${query['limit'] ?? 20}') ?? 20;
      final before = int.tryParse('${query['before'] ?? ''}');
      final items = _notifications
          .where((n) => before == null || (n['id'] as int) < before)
          .toList();
      final page = items.take(limit).toList();
      return {
        'notifications': page,
        'has_more': items.length > page.length,
        'unread': _notifications.where((n) => n['read'] != true).length,
      };
    }
    if (method == 'POST' && path == '/notifications/read') {
      final all = body['all'] == true;
      final ids = (body['ids'] as List?)?.cast<int>() ?? const <int>[];
      for (final n in _notifications) {
        if (all || ids.contains(n['id'])) n['read'] = true;
      }
      return {'unread': _notifications.where((n) => n['read'] != true).length};
    }

    throw const _MockError(404, 'not_found', 'Not found.');
  }

  // --------------------------------------------------------------- handlers

  Map<String, dynamic> _login(Map<dynamic, dynamic> body) {
    final email = '${body['email'] ?? ''}'.trim();
    final password = '${body['password'] ?? ''}';
    if (email.isEmpty || password.isEmpty || body['device_id'] == null) {
      throw const _MockError(
        422,
        'validation',
        'Enter your email and password.',
      );
    }
    if (password == 'wrong') {
      throw const _MockError(
        401,
        'invalid_credentials',
        'Incorrect email or password.',
      );
    }
    return {
      ..._tokens(),
      'panel': {..._panel, 'email': email},
    };
  }

  Map<String, dynamic> _tokens() {
    _tokenCounter++;
    final now = DateTime.now();
    return {
      'token_type': 'Bearer',
      'access_token': 'fmpa_mock_$_tokenCounter',
      'access_expires_at': _iso(now.add(const Duration(hours: 24))),
      'refresh_token': 'fmpr_mock_$_tokenCounter',
      'refresh_expires_at': _iso(now.add(const Duration(days: 90))),
    };
  }

  void _requireToken(RequestOptions options) {
    final auth = options.headers['Authorization'];
    if (auth is! String || !auth.startsWith('Bearer ')) {
      throw const _MockError(401, 'unauthorized', 'Please sign in again.');
    }
  }

  Map<String, dynamic> _accept(int id, Map<dynamic, dynamic> body) {
    final request = _findRequest(id);
    if (id == 42) {
      _requests.removeWhere((r) => r['request_id'] == id);
      throw const _MockError(
        409,
        'already_taken',
        'Sorry, this interview has already been taken.',
      );
    }
    final slotStart = body['slot_start'];
    final slots = (request['slots'] as List).cast<Map<String, dynamic>>();
    final slot = slots.where((s) => s['start'] == slotStart).firstOrNull;
    if (slot == null) {
      throw const _MockError(
        422,
        'invalid_slot',
        'Please pick one of the listed times.',
      );
    }
    if (slot['available'] != true) {
      throw _MockError(
        409,
        'slot_clash',
        '${slot['clash'] ?? 'This time clashes with another interview.'}',
      );
    }
    _requests.removeWhere((r) => r['request_id'] == id);
    final interview = _interview(
      id: request['interview_id'] as int,
      job: request['job_title'] as String,
      candidate: request['candidate_name'] as String,
      start: DateTime.parse(slot['start'] as String),
      minutes: request['duration_minutes'] as int,
      amount: request['panel_amount'] as int,
    );
    _interviews.insert(0, interview);
    return {
      'message': 'Interview booked. The joining link has been emailed to you.',
      'interview': interview,
    };
  }

  Map<String, dynamic> _interviewList(Map<String, dynamic> query) {
    final filter = '${query['filter'] ?? 'upcoming'}';
    final page = int.tryParse('${query['page'] ?? 1}') ?? 1;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    bool matches(Map<String, dynamic> i) {
      final start = DateTime.parse(i['start'] as String).toLocal();
      return switch (filter) {
        'completed' => i['status'] == 'C',
        'today' =>
          !start.isBefore(today) &&
              start.isBefore(today.add(const Duration(days: 1))),
        _ =>
          i['status'] != 'C' &&
              start.isAfter(now.subtract(const Duration(hours: 2))),
      };
    }

    final all = _interviews.where(matches).toList()
      ..sort(
        (a, b) => filter == 'completed'
            ? (b['start'] as String).compareTo(a['start'] as String)
            : (a['start'] as String).compareTo(b['start'] as String),
      );
    const perPage = 20;
    final items = all.skip((page - 1) * perPage).take(perPage).map((i) {
      final copy = Map<String, dynamic>.from(i);
      for (final k in const [
        'comments_to_interviewer',
        'interviewer_instructions',
        'briefing_video_url',
        'reference_url',
      ]) {
        copy.remove(k);
      }
      return copy;
    }).toList();
    return {
      'interviews': items,
      'has_more': all.length > page * perPage,
      'filter': filter,
      'page': page,
    };
  }

  Map<String, dynamic> _findRequest(int id) {
    final r = _requests.where((r) => r['request_id'] == id).firstOrNull;
    if (r == null) {
      throw const _MockError(
        409,
        'already_taken',
        'Sorry, this interview has already been taken.',
      );
    }
    return r;
  }

  Map<String, dynamic> _findInterview(int id) {
    final i = _interviews.where((i) => i['interview_id'] == id).firstOrNull;
    if (i == null) {
      throw const _MockError(
        404,
        'not_found',
        'This interview is not available.',
      );
    }
    return i;
  }

  Map<String, dynamic> _listShape(Map<String, dynamic> r) => {
    for (final e in r.entries)
      if (!const {
        'comments_to_interviewer',
        'interviewer_instructions',
        'briefing_video_url',
        'reference_url',
        'declined',
      }.contains(e.key))
        e.key: e.key == 'slots'
            ? [
                for (final s in (e.value as List).cast<Map<String, dynamic>>())
                  {'start': s['start'], 'end': s['end']},
              ]
            : e.value,
  };

  // ------------------------------------------------------------------ seed

  void _seed() {
    final now = DateTime.now();
    DateTime at(int days, int hour, [int minute = 0]) {
      final d = now.add(Duration(days: days));
      return DateTime(d.year, d.month, d.day, hour, minute);
    }

    _requests.addAll([
      _request(
        41,
        101,
        'Java Developer',
        'Ravi Kumar',
        'open',
        'primary',
        '3-6 years',
        750,
        60,
        [
          _slot(
            at(1, 15),
            60,
            available: false,
            clash: 'You have an interview at 03:00 PM - 04:00 PM',
          ),
          _slot(at(1, 17), 60),
          _slot(at(2, 11), 60),
        ],
        candidateExperience: '4 years',
        received: now.subtract(const Duration(minutes: 5)),
      ),
      _request(
        42,
        102,
        'Flutter Developer',
        'Meera Nair',
        'open',
        'secondary',
        '2-4 years',
        600,
        45,
        [_slot(at(1, 10), 45), _slot(at(1, 12, 30), 45)],
        candidateExperience: '3 years',
        received: now.subtract(const Duration(hours: 1)),
      ),
      _request(
        43,
        103,
        'Data Analyst',
        'Suresh Babu',
        'reschedule',
        'primary',
        '5-8 years',
        900,
        60,
        [_slot(at(3, 16), 60)],
        candidateExperience: '6 years',
        received: now.subtract(const Duration(hours: 3)),
      ),
    ]);

    _interviews.addAll([
      _interview(
        id: 90,
        job: 'Android Developer',
        candidate: 'Rahul Menon',
        start: now.add(const Duration(minutes: 25)),
        minutes: 60,
        amount: 750,
        canConfirm: true,
      ),
      _interview(
        id: 91,
        job: 'React Developer',
        candidate: 'Divya S',
        start: at(2, 14),
        minutes: 60,
        amount: 650,
        confirmation: 'confirmed',
      ),
      _interview(
        id: 80,
        job: 'QA Engineer',
        candidate: 'Kiran Raj',
        start: at(-3, 11),
        minutes: 45,
        amount: 500,
        status: 'C',
        canConfirm: false,
      ),
      _interview(
        id: 81,
        job: 'Python Developer',
        candidate: 'Asha Thomas',
        start: at(-6, 15),
        minutes: 60,
        amount: 750,
        status: 'C',
        canConfirm: false,
      ),
    ]);

    _notifications.addAll([
      _notification(
        320,
        'new_request',
        'New interview request',
        'Java Developer · ${_short(at(1, 15))} (+2 more).',
        now.subtract(const Duration(minutes: 5)),
        requestId: 41,
        interviewId: 101,
      ),
      _notification(
        319,
        'confirm_attendance',
        'Confirm your interview',
        'Android Developer starts in 30 minutes. Tap to confirm.',
        now.subtract(const Duration(minutes: 5)),
        interviewId: 90,
      ),
      _notification(
        318,
        'request_updated',
        'New time offered',
        'Data Analyst · ${_short(at(3, 16))}.',
        now.subtract(const Duration(hours: 3)),
        requestId: 43,
        interviewId: 103,
        read: true,
      ),
    ]);
  }

  Map<String, dynamic> _request(
    int id,
    int interviewId,
    String job,
    String candidate,
    String type,
    String tier,
    String experience,
    int amount,
    int minutes,
    List<Map<String, dynamic>> slots, {
    required DateTime received,
    String? candidateExperience,
  }) => {
    'request_id': id,
    'request_type': type,
    'tier': tier,
    'received_at': _iso(received),
    'interview_id': interviewId,
    'job_title': job,
    'candidate_name': candidate,
    'interview_level': 1,
    'total_levels': 2,
    'experience': experience,
    'candidate_experience': candidateExperience,
    'panel_amount': amount,
    'duration_minutes': minutes,
    'jd_url': 'https://newdev.futuremug.com/job/sample',
    'slots': slots,
    'comments_to_interviewer': 'Focus on fundamentals and problem solving.',
    'interviewer_instructions': 'Ask 2 coding questions.',
    'briefing_video_url': null,
    'reference_url': null,
    'declined': false,
  };

  Map<String, dynamic> _slot(
    DateTime start,
    int minutes, {
    bool available = true,
    String? clash,
  }) => {
    'start': _iso(start),
    'end': _iso(start.add(Duration(minutes: minutes))),
    'available': available,
    'clash': clash,
  };

  Map<String, dynamic> _interview({
    required int id,
    required String job,
    required String candidate,
    required DateTime start,
    required int minutes,
    required int amount,
    String status = 'S',
    String? confirmation,
    bool canConfirm = true,
  }) => {
    'interview_id': id,
    'status': status,
    'status_label': switch (status) {
      'C' => 'Completed',
      'CA' => 'Cancelled',
      'RS1' || 'RS2' => 'Rescheduled',
      _ => 'Scheduled',
    },
    'job_title': job,
    'candidate_name': candidate,
    'interview_level': 1,
    'start': _iso(start),
    'end': _iso(start.add(Duration(minutes: minutes))),
    'panel_amount': amount,
    'join_url': status == 'S'
        ? 'https://newdev.futuremug.com/interview_futuremug/sample'
        : null,
    'jd_url': 'https://newdev.futuremug.com/job/sample',
    'confirmation': confirmation,
    'can_confirm': canConfirm,
    'comments_to_interviewer': 'Focus on architecture.',
    'interviewer_instructions': 'Ask 2 coding questions.',
    'briefing_video_url': null,
    'reference_url': null,
  };

  Map<String, dynamic> _notification(
    int id,
    String type,
    String title,
    String body,
    DateTime created, {
    int? requestId,
    int? interviewId,
    bool read = false,
  }) => {
    'id': id,
    'type': type,
    'title': title,
    'body': body,
    'data': {
      'type': type,
      if (requestId != null) 'request_id': requestId,
      if (interviewId != null) 'interview_id': interviewId,
      'notification_id': id,
    },
    'interview_id': interviewId,
    'request_id': requestId,
    'created_at': _iso(created),
    'read': read,
  };

  /// ISO 8601 in India time, as the API sends.
  static String _iso(DateTime local) {
    final ist = local.toUtc().add(const Duration(hours: 5, minutes: 30));
    String two(int v) => v.toString().padLeft(2, '0');
    return '${ist.year}-${two(ist.month)}-${two(ist.day)}'
        'T${two(ist.hour)}:${two(ist.minute)}:${two(ist.second)}+05:30';
  }

  static String _short(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '${d.day}/${d.month}, $h:$m ${d.hour < 12 ? 'AM' : 'PM'}';
  }
}

class _MockError implements Exception {
  const _MockError(this.status, this.code, this.message);

  final int status;
  final String code;
  final String message;
}
