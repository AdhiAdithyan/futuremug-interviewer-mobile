import 'package:dio/dio.dart';
import 'package:futuremug_interviewer/core/network/api_exception.dart';

/// Adds `Authorization: Bearer` (plus the `X-Panel-Token` fallback for
/// proxies that strip `Authorization`, API v1.2 §01) and handles 401s (API v1 §01–02):
///
/// * `401 token_expired` → call `/auth/refresh`, store the new pair, retry
///   the original call once.
/// * any other 401 (or a failed refresh) → [onSessionEnded], which clears
///   the tokens and shows the login screen.
///
/// Parallel 401s share one refresh call.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required this.dio,
    required this.readAccessToken,
    required this.refreshTokens,
    required this.onSessionEnded,
  });

  /// Put `extra: {AuthInterceptor.skipAuth: true}` on login, refresh and
  /// app-version (the three calls that need no token).
  static const String skipAuth = 'skipAuth';
  static const String _retried = 'authRetried';

  final Dio dio;
  final Future<String?> Function() readAccessToken;

  /// Returns the new access token, or `null` if the refresh failed.
  final Future<String?> Function() refreshTokens;
  final void Function() onSessionEnded;

  Future<String?>? _refreshing;

  static void _setToken(RequestOptions options, String token) {
    options.headers['Authorization'] = 'Bearer $token';
    options.headers['X-Panel-Token'] = token;
  }

  Future<String?> _refreshOnce() {
    return _refreshing ??= refreshTokens().whenComplete(
      () => _refreshing = null,
    );
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra[skipAuth] != true) {
      final token = await readAccessToken();
      if (token != null && token.isNotEmpty) {
        _setToken(options, token);
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final isAuthenticatedCall = options.extra[skipAuth] != true;
    if (!isAuthenticatedCall || err.response?.statusCode != 401) {
      return handler.next(err);
    }

    final (code, _) = ApiException.readError(err.response?.data);
    if (code == 'token_expired' && options.extra[_retried] != true) {
      final newToken = await _refreshOnce();
      if (newToken != null) {
        try {
          _setToken(options, newToken);
          options.extra[_retried] = true;
          final response = await dio.fetch<dynamic>(options);
          return handler.resolve(response);
        } on DioException catch (retryError) {
          return handler.next(retryError);
        }
      }
    }

    onSessionEnded();
    handler.next(err);
  }
}
