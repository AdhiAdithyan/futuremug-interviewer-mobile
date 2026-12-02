import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:futuremug_interviewer/core/config/app_config.dart';
import 'package:futuremug_interviewer/core/config/device_identity.dart';
import 'package:futuremug_interviewer/core/network/api_client.dart';
import 'package:futuremug_interviewer/core/network/api_exception.dart';
import 'package:futuremug_interviewer/core/security/secure_storage_service.dart';
import 'package:futuremug_interviewer/features/authentication/data/auth_repository.dart';

const _liveUrl = 'https://futuremug.co.in/v1/api/panel';
const _device = DeviceIdentity(
  deviceId: 'device-1',
  platform: 'android',
  appVersion: '1.0.2',
  deviceName: 'Test phone',
);
const _panel = {'id': 7, 'name': 'Asha', 'email': 'asha@example.com'};

/// Records calls to other servers instead of making them.
class _FakeApi extends ApiClient {
  _FakeApi({this.expiredTokens = const {}}) : super(Dio());

  final Set<String> expiredTokens;
  final calls = <String>[];
  final done = Completer<void>();

  @override
  Future<Map<String, dynamic>> deleteTo(
    String baseUrl,
    String path, {
    required String accessToken,
  }) async {
    calls.add('DELETE $baseUrl$path $accessToken');
    if (expiredTokens.contains(accessToken)) {
      throw const UnauthorizedException('expired', code: 'token_expired');
    }
    done.complete();
    return const {};
  }

  @override
  Future<Map<String, dynamic>> postTo(
    String baseUrl,
    String path, {
    Object? body,
  }) async {
    calls.add('POST $baseUrl$path');
    return const {'access_token': 'fresh-access', 'refresh_token': 'r2'};
  }
}

Future<SecureStorageService> _storageWith(Map<String, String> values) async {
  FlutterSecureStorage.setMockInitialValues(values);
  return SecureStorageService(const FlutterSecureStorage());
}

Map<String, String> _session({String? baseUrl}) => {
  'fm_access_token': 'old-access',
  'fm_refresh_token': 'old-refresh',
  'fm_panel_json': '{"id":7,"name":"Asha","email":"asha@example.com"}',
  'fm_session_base_url': ?baseUrl,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a pre-1.0.2 session on a live build is signed out and its push '
      'token removed from staging', () async {
    final storage = await _storageWith(_session());
    final api = _FakeApi();
    final repo = AuthRepository(api, storage, _device, _liveUrl);

    expect(await repo.restoreSession(), isNull);
    expect(await storage.readAccessToken(), isNull);
    await api.done.future;
    expect(api.calls, [
      'DELETE ${AppConfig.stagingBaseUrl}/devices/push-token old-access',
    ]);
  });

  test('an expired old token is refreshed once on the old server', () async {
    final storage = await _storageWith(_session());
    final api = _FakeApi(expiredTokens: {'old-access'});
    final repo = AuthRepository(api, storage, _device, _liveUrl);

    expect(await repo.restoreSession(), isNull);
    await api.done.future;
    expect(api.calls, [
      'DELETE ${AppConfig.stagingBaseUrl}/devices/push-token old-access',
      'POST ${AppConfig.stagingBaseUrl}/auth/refresh',
      'DELETE ${AppConfig.stagingBaseUrl}/devices/push-token fresh-access',
    ]);
  });

  test('a pre-1.0.2 session on a staging build is kept', () async {
    final storage = await _storageWith(_session());
    final api = _FakeApi();
    final repo = AuthRepository(
      api,
      storage,
      _device,
      AppConfig.stagingBaseUrl,
    );

    final panel = await repo.restoreSession();
    expect(panel?.name, _panel['name']);
    expect(await storage.readSessionBaseUrl(), AppConfig.stagingBaseUrl);
    expect(api.calls, isEmpty);
  });

  test('a session from the same server is kept', () async {
    final storage = await _storageWith(_session(baseUrl: _liveUrl));
    final api = _FakeApi();
    final repo = AuthRepository(api, storage, _device, _liveUrl);

    expect(await repo.restoreSession(), isNotNull);
    expect(api.calls, isEmpty);
  });
}
