import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/config/device_identity.dart';
import 'package:futuremug_interviewer/core/network/api_client.dart';
import 'package:futuremug_interviewer/core/utils/json_read.dart';

/// `GET /app-version` (no token).
class AppVersionInfo {
  const AppVersionInfo({
    required this.forceUpdate,
    required this.updateAvailable,
    this.minVersion,
    this.latestVersion,
    this.storeUrl,
  });

  factory AppVersionInfo.fromJson(Map<String, dynamic> json) => AppVersionInfo(
        forceUpdate: JsonRead.boolean(json['force_update']),
        updateAvailable: JsonRead.boolean(json['update_available']),
        minVersion: JsonRead.stringOrNull(json['min_version']),
        latestVersion: JsonRead.stringOrNull(json['latest_version']),
        storeUrl: JsonRead.stringOrNull(json['store_url']),
      );

  static const none = AppVersionInfo(forceUpdate: false, updateAvailable: false);

  final bool forceUpdate;
  final bool updateAvailable;
  final String? minVersion;
  final String? latestVersion;
  final String? storeUrl;
}

class AppVersionRepository {
  AppVersionRepository(this._api, this._device);

  final ApiClient _api;
  final DeviceIdentity _device;

  Future<AppVersionInfo> check() async {
    final data = await _api.get(
      '/app-version',
      query: {'platform': _device.platform, 'version': _device.appVersion},
      options: ApiClient.publicCall,
    );
    return AppVersionInfo.fromJson(data);
  }
}

final appVersionRepositoryProvider = Provider<AppVersionRepository>(
  (ref) => AppVersionRepository(
    ref.watch(apiClientProvider),
    ref.watch(deviceIdentityProvider),
  ),
);

/// Result of the start-up version check. The router blocks the app while
/// `forceUpdate` is true.
final appVersionProvider = StateProvider<AppVersionInfo?>((ref) => null);
