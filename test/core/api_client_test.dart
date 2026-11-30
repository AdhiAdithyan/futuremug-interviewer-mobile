import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:futuremug_interviewer/core/network/api_client.dart';
import 'package:futuremug_interviewer/core/network/api_exception.dart';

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
}
