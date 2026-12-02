import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Tokens, the install id and the cached panel, kept in Keychain / Keystore.
class SecureStorageService {
  SecureStorageService(this._storage);

  final FlutterSecureStorage _storage;

  static const _accessTokenKey = 'fm_access_token';
  static const _refreshTokenKey = 'fm_refresh_token';
  static const _panelKey = 'fm_panel_json';
  static const _deviceIdKey = 'fm_device_id';
  static const _pushOptOutKey = 'fm_push_opt_out';
  static const _sessionBaseUrlKey = 'fm_session_base_url';

  /// The API base URL that issued the stored session. Absent for sessions
  /// saved before 1.0.2, which may have come from the staging server.
  Future<String?> readSessionBaseUrl() =>
      _storage.read(key: _sessionBaseUrlKey);

  Future<void> saveSessionBaseUrl(String baseUrl) =>
      _storage.write(key: _sessionBaseUrlKey, value: baseUrl);

  Future<String?> readAccessToken() => _storage.read(key: _accessTokenKey);

  Future<String?> readRefreshToken() => _storage.read(key: _refreshTokenKey);

  /// Each refresh returns a new pair and kills the old refresh token, so
  /// always store both.
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: _accessTokenKey, value: accessToken);
    await _storage.write(key: _refreshTokenKey, value: refreshToken);
  }

  Future<Map<String, dynamic>?> readPanelJson() async {
    final raw = await _storage.read(key: _panelKey);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  Future<void> savePanelJson(Map<String, dynamic> json) =>
      _storage.write(key: _panelKey, value: jsonEncode(json));

  Future<String?> readDeviceId() => _storage.read(key: _deviceIdKey);

  Future<void> saveDeviceId(String id) =>
      _storage.write(key: _deviceIdKey, value: id);

  /// True once the panel turned notifications off in Settings.
  Future<bool> readPushOptOut() async =>
      await _storage.read(key: _pushOptOutKey) == 'true';

  Future<void> savePushOptOut({required bool optedOut}) => optedOut
      ? _storage.write(key: _pushOptOutKey, value: 'true')
      : _storage.delete(key: _pushOptOutKey);

  /// Signs the device out. The install id is kept.
  Future<void> clearSession() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
    await _storage.delete(key: _panelKey);
    await _storage.delete(key: _pushOptOutKey);
    await _storage.delete(key: _sessionBaseUrlKey);
  }
}

final flutterSecureStorageProvider = Provider<FlutterSecureStorage>(
  (ref) => const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  ),
);

final secureStorageServiceProvider = Provider<SecureStorageService>(
  (ref) => SecureStorageService(ref.watch(flutterSecureStorageProvider)),
);
