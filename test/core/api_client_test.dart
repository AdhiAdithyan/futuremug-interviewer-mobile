import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:futuremug_interviewer/core/network/api_client.dart';
import 'package:futuremug_interviewer/core/network/api_exception.dart';
import 'package:futuremug_interviewer/core/network/interceptors/auth_interceptor.dart';
import 'package:futuremug_interviewer/core/network/interceptors/logging_interceptor.dart';

DioException _bad(int status, Map<String, dynamic> body) {
  final options = RequestOptions(path: '/x');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response<dynamic>(
      requestOptions: options,
      statusCode: status,
      data: body,
    ),
  );
}

/// Records each request's headers and answers with an ok envelope.
class _Capture extends Interceptor {
  final List<Map<String, dynamic>> headers = [];

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    headers.add(Map.of(options.headers));
    handler.resolve(
      Response<dynamic>(
        requestOptions: options,
        statusCode: 200,
        data: {'ok': true, 'data': <String, dynamic>{}},
      ),
    );
  }
}

void main() {
  test('unwraps the ok envelope', () {
    expect(
      ApiClient.unwrapEnvelope({
        'ok': true,
        'data': {'a': 1},
      }),
      {'a': 1},
    );
  });

  test('ok:false throws with the server code and message', () {
    expect(
      () => ApiClient.unwrapEnvelope({
        'ok': false,
        'error': {'code': 'x', 'message': 'Nope'},
      }),
      throwsA(
        isA<ApiException>()
            .having((e) => e.code, 'code', 'x')
            .having((e) => e.message, 'message', 'Nope'),
      ),
    );
  });

  test('maps 409 already_taken to ConflictException with the message', () {
    final e = ApiException.from(
      _bad(409, {
        'ok': false,
        'error': {
          'code': 'already_taken',
          'message': 'Sorry, this interview has already been taken.',
        },
      }),
    );
    expect(e, isA<ConflictException>());
    expect(e.code, 'already_taken');
    expect(e.message, 'Sorry, this interview has already been taken.');
  });

  test('maps 401 invalid_credentials and 429', () {
    expect(
      ApiException.from(
        _bad(401, {
          'ok': false,
          'error': {'code': 'invalid_credentials', 'message': 'Wrong'},
        }),
      ),
      isA<UnauthorizedException>(),
    );
    expect(
      ApiException.from(_bad(429, {'ok': false})),
      isA<RateLimitedException>(),
    );
  });

  test('connection errors become NetworkException', () {
    expect(
      ApiException.from(
        DioException(
          requestOptions: RequestOptions(path: '/x'),
          type: DioExceptionType.connectionError,
        ),
      ),
      isA<NetworkException>(),
    );
  });

  test('200 with ok:false maps by error code', () {
    expect(
      () => ApiClient.unwrapEnvelope({
        'ok': false,
        'error': {'code': 'already_taken', 'message': 'Taken'},
      }),
      throwsA(
        isA<ConflictException>()
            .having((e) => e.code, 'code', 'already_taken')
            .having((e) => e.message, 'message', 'Taken'),
      ),
    );
    expect(
      () => ApiClient.unwrapEnvelope({
        'ok': false,
        'error': {'code': 'something_new', 'message': 'Hm'},
      }),
      throwsA(isA<UnknownApiException>()),
    );
  });

  test('authenticated calls send Authorization and X-Panel-Token', () async {
    final dio = Dio();
    final capture = _Capture();
    dio.interceptors.addAll([
      AuthInterceptor(
        dio: dio,
        readAccessToken: () async => 'tok',
        refreshTokens: () async => null,
        onSessionEnded: () {},
      ),
      capture,
    ]);
    final api = ApiClient(dio);

    await api.get('/me');
    await api.post('/auth/login', options: ApiClient.publicCall);

    expect(capture.headers[0]['Authorization'], 'Bearer tok');
    expect(capture.headers[0]['X-Panel-Token'], 'tok');
    expect(capture.headers[1].containsKey('Authorization'), isFalse);
    expect(capture.headers[1].containsKey('X-Panel-Token'), isFalse);
  });

  test('logging redacts both token headers', () {
    expect(
      LoggingInterceptor.redactHeaders({
        'Authorization': 'Bearer tok',
        'X-Panel-Token': 'tok',
        'X-App-Version': '1.0.0',
      }),
      {
        'Authorization': '***',
        'X-Panel-Token': '***',
        'X-App-Version': '1.0.0',
      },
    );
  });
}
