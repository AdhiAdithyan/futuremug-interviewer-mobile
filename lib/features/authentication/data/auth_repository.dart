import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/config/app_config.dart';
import 'package:futuremug_interviewer/core/config/device_identity.dart';
import 'package:futuremug_interviewer/core/logging/app_logger.dart';
import 'package:futuremug_interviewer/core/network/api_client.dart';
import 'package:futuremug_interviewer/core/network/api_exception.dart';
import 'package:futuremug_interviewer/core/security/secure_storage_service.dart';
import 'package:futuremug_interviewer/features/authentication/domain/panel.dart';

/// Sign-in, sessions and push-token registration (API v1 §02).
class AuthRepository {
  AuthRepository(this._api, this._storage, this._device, this._baseUrl);

  final ApiClient _api;
  final SecureStorageService _storage;
  final DeviceIdentity _device;

  /// The API this build talks to. A stored session from any other server
  /// is dropped rather than sent here.
  final String _baseUrl;

  /// The cached panel if tokens are stored, else null.
  ///
  /// A session that another server issued (such as the staging session of
  /// a pre-1.0.2 prod build) is signed out here, and this device's push
  /// token is removed from that server in the background so it stops
  /// sending notifications.
  Future<Panel?> restoreSession() async {
    final token = await _storage.readAccessToken();
    final refresh = await _storage.readRefreshToken();
    if (token == null || refresh == null) return null;

    final sessionUrl =
        await _storage.readSessionBaseUrl() ?? AppConfig.stagingBaseUrl;
    if (sessionUrl != _baseUrl) {
      await _storage.clearSession();
      unawaited(
        _unregisterPushOn(
          sessionUrl,
          accessToken: token,
          refreshToken: refresh,
        ),
      );
      return null;
    }
    // Sessions saved before 1.0.2 have no URL yet.
    await _storage.saveSessionBaseUrl(_baseUrl);

    final json = await _storage.readPanelJson();
    return json == null ? null : Panel.fromJson(json);
  }

  /// Best effort: removes this device's push token on [baseUrl], refreshing
  /// the old session there once if its access token has expired.
  Future<void> _unregisterPushOn(
    String baseUrl, {
    required String accessToken,
    required String refreshToken,
  }) async {
    const path = '/devices/push-token';
    try {
      try {
        await _api.deleteTo(baseUrl, path, accessToken: accessToken);
      } on UnauthorizedException {
        final data = await _api.postTo(
          baseUrl,
          '/auth/refresh',
          body: {'refresh_token': refreshToken},
        );
        final fresh = data['access_token'] as String?;
        if (fresh == null) return;
        await _api.deleteTo(baseUrl, path, accessToken: fresh);
      }
      AppLogger.debug('Removed the push token from the old server');
    } on Object catch (error) {
      AppLogger.warning('Could not remove the push token on $baseUrl: $error');
    }
  }

  Future<Panel> login({
    required String email,
    required String password,
    String? fcmToken,
  }) async {
    final data = await _api.post(
      '/auth/login',
      body: {
        'email': email,
        'password': password,
        'device_id': _device.deviceId,
        'platform': _device.platform,
        'app_version': _device.appVersion,
        'device_name': _device.deviceName,
        if (fcmToken != null && fcmToken.isNotEmpty) 'fcm_token': fcmToken,
      },
      options: ApiClient.publicCall,
    );
    await _storage.saveTokens(
      accessToken: data['access_token'] as String,
      refreshToken: data['refresh_token'] as String,
    );
    await _storage.saveSessionBaseUrl(_baseUrl);
    final panel = Panel.fromJson(
      (data['panel'] as Map<String, dynamic>?) ?? const {},
    );
    await _storage.savePanelJson(panel.toJson());
    return panel;
  }

  Future<MeSummary> me() async {
    final summary = MeSummary.fromJson(await _api.get('/me'));
    await _storage.savePanelJson(summary.panel.toJson());
    return summary;
  }

  /// Ends this device's session on the server (best effort) and clears
  /// local tokens.
  Future<void> logout() async {
    try {
      await _api.post('/auth/logout');
    } on Object catch (error) {
      AppLogger.warning('Logout call failed: $error');
    }
    await _storage.clearSession();
  }

  Future<void> clearLocalSession() => _storage.clearSession();

  Future<bool> registerPushToken(String fcmToken) async {
    final data = await _api.post(
      '/devices/push-token',
      body: {'fcm_token': fcmToken},
    );
    await _storage.savePushOptOut(optedOut: false);
    return data['push_enabled'] == true;
  }

  Future<void> unregisterPushToken() async {
    await _api.delete('/devices/push-token');
    await _storage.savePushOptOut(optedOut: true);
  }

  /// Whether the panel turned notifications off on this device.
  Future<bool> pushOptedOut() => _storage.readPushOptOut();
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(
    ref.watch(apiClientProvider),
    ref.watch(secureStorageServiceProvider),
    ref.watch(deviceIdentityProvider),
    ref.watch(appConfigProvider).baseUrl,
  ),
);
