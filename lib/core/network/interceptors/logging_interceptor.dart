import 'package:dio/dio.dart';
import 'package:futuremug_interviewer/core/logging/app_logger.dart';

/// Debug-only request log. Never prints passwords or tokens.
class LoggingInterceptor extends Interceptor {
  static const _redactedKeys = {
    'password',
    'access_token',
    'refresh_token',
    'fcm_token',
  };

  /// Header names are case-insensitive, so compare in lower case.
  static const _redactedHeaders = {'authorization', 'x-panel-token'};

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    AppLogger.debug(
      '→ ${options.method} ${options.path} ${_redact(options.data)} '
      'headers: ${redactHeaders(options.headers)}',
    );
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    AppLogger.debug(
      '← ${response.statusCode} ${response.requestOptions.method} '
      '${response.requestOptions.path}',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    AppLogger.debug(
      '✕ ${err.response?.statusCode ?? err.type.name} '
      '${err.requestOptions.method} ${err.requestOptions.path}',
    );
    handler.next(err);
  }

  /// Headers with token values replaced by `***`.
  static Map<String, dynamic> redactHeaders(Map<String, dynamic> headers) => {
    for (final entry in headers.entries)
      entry.key: _redactedHeaders.contains(entry.key.toLowerCase())
          ? '***'
          : entry.value,
  };

  static Object? _redact(Object? data) {
    if (data is! Map) return data;
    return {
      for (final entry in data.entries)
        entry.key: _redactedKeys.contains(entry.key) ? '***' : entry.value,
    };
  }
}
