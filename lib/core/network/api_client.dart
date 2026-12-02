import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/config/app_config.dart';
import 'package:futuremug_interviewer/core/config/device_identity.dart';
import 'package:futuremug_interviewer/core/logging/app_logger.dart';
import 'package:futuremug_interviewer/core/network/api_exception.dart';
import 'package:futuremug_interviewer/core/network/interceptors/auth_interceptor.dart';
import 'package:futuremug_interviewer/core/network/interceptors/logging_interceptor.dart';
import 'package:futuremug_interviewer/core/network/mock/mock_api_interceptor.dart';
import 'package:futuremug_interviewer/core/security/secure_storage_service.dart';

/// Thin wrapper over Dio used by every repository.
///
/// * Unwraps `{ ok, data }` and returns `data`.
/// * Throws only [ApiException] subtypes.
class ApiClient {
  ApiClient(this._dio);

  final Dio _dio;

  /// Login, refresh and app-version send no token.
  static final Options publicCall = Options(
    extra: const {AuthInterceptor.skipAuth: true},
  );

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
    Options? options,
  }) => _send(
    () => _dio.get<dynamic>(path, queryParameters: query, options: options),
  );

  Future<Map<String, dynamic>> post(
    String path, {
    Object? body,
    Options? options,
  }) => _send(
    () => _dio.post<dynamic>(path, data: body ?? const {}, options: options),
  );

  Future<Map<String, dynamic>> delete(String path, {Options? options}) =>
      _send(() => _dio.delete<dynamic>(path, options: options));

  /// POSTs to [path] on another server ([baseUrl]), with no token and no
  /// refresh. Used to clean up a session left on a server this build no
  /// longer talks to.
  Future<Map<String, dynamic>> postTo(
    String baseUrl,
    String path, {
    Object? body,
  }) => post('$baseUrl$path', body: body, options: publicCall);

  /// DELETEs [path] on another server ([baseUrl]) with [accessToken]. A 401
  /// is thrown, never refreshed against this build's server.
  Future<Map<String, dynamic>> deleteTo(
    String baseUrl,
    String path, {
    required String accessToken,
  }) => delete(
    '$baseUrl$path',
    options: Options(
      extra: const {AuthInterceptor.skipAuth: true},
      headers: {
        'Authorization': 'Bearer $accessToken',
        'X-Panel-Token': accessToken,
      },
    ),
  );

  Future<Map<String, dynamic>> _send(
    Future<Response<dynamic>> Function() request,
  ) async {
    try {
      final response = await request();
      return unwrapEnvelope(response.data);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  /// Returns `data` from `{ ok: true, data: {...} }`. A body with
  /// `ok: false` (even on HTTP 200) is turned into an [ApiException].
  @visibleForTesting
  static Map<String, dynamic> unwrapEnvelope(Object? body) {
    if (body is Map<String, dynamic>) {
      if (body['ok'] == false) {
        final (code, message) = ApiException.readError(body);
        throw ApiException.fromCode(code, message);
      }
      final data = body['data'];
      if (data is Map<String, dynamic>) return data;
      return const {};
    }
    return const {};
  }
}

/// Called when the session can't continue (revoked, or refresh failed).
/// The auth controller overrides this to sign the panel out.
final sessionEndedCallbackProvider = Provider<void Function()>((ref) => () {});

/// One mock server per app run, shared by the main and refresh clients.
final mockApiProvider = Provider<MockApiInterceptor>((ref) {
  final config = ref.watch(appConfigProvider);
  return MockApiInterceptor(latency: config.mockLatency);
});

BaseOptions _baseOptions(AppConfig config, DeviceIdentity device) =>
    BaseOptions(
      baseUrl: config.baseUrl,
      connectTimeout: config.connectTimeout,
      receiveTimeout: config.receiveTimeout,
      sendTimeout: config.sendTimeout,
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'X-App-Version': device.appVersion,
      },
    );

final dioProvider = Provider<Dio>((ref) {
  final config = ref.watch(appConfigProvider);
  final device = ref.watch(deviceIdentityProvider);
  final storage = ref.watch(secureStorageServiceProvider);

  final dio = Dio(_baseOptions(config, device));

  // Separate client for /auth/refresh so it never loops through the
  // auth interceptor.
  final refreshDio = Dio(_baseOptions(config, device));
  if (config.isMock) refreshDio.interceptors.add(ref.read(mockApiProvider));

  Future<String?> refreshTokens() async {
    final refreshToken = await storage.readRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) return null;
    try {
      final response = await refreshDio.post<dynamic>(
        '/auth/refresh',
        data: {'refresh_token': refreshToken},
      );
      final data = ApiClient.unwrapEnvelope(response.data);
      final access = data['access_token'] as String?;
      final refresh = data['refresh_token'] as String?;
      if (access == null || refresh == null) return null;
      await storage.saveTokens(accessToken: access, refreshToken: refresh);
      return access;
    } on Object catch (error) {
      AppLogger.warning('Token refresh failed: $error');
      return null;
    }
  }

  dio.interceptors.addAll([
    AuthInterceptor(
      dio: dio,
      readAccessToken: storage.readAccessToken,
      refreshTokens: refreshTokens,
      onSessionEnded: () => ref.read(sessionEndedCallbackProvider)(),
    ),
    if (kDebugMode) LoggingInterceptor(),
    // Must be last: it answers the request after the others added headers.
    if (config.isMock) ref.read(mockApiProvider),
  ]);

  ref.onDispose(() {
    dio.close();
    refreshDio.close();
  });
  return dio;
});

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(ref.watch(dioProvider)),
);
