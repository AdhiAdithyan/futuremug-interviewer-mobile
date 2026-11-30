import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/security/secure_storage_service.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:uuid/uuid.dart';

/// Values the login call needs about this install (API v1 §02).
class DeviceIdentity {
  const DeviceIdentity({
    required this.deviceId,
    required this.platform,
    required this.appVersion,
    required this.deviceName,
  });

  /// Install id the app generates once and keeps.
  final String deviceId;

  /// `android` or `ios`.
  final String platform;
  final String appVersion;
  final String deviceName;
}

/// Loaded once at start-up in `main.dart` and overridden into the scope.
final deviceIdentityProvider = Provider<DeviceIdentity>(
  (ref) => const DeviceIdentity(
    deviceId: 'test-device',
    platform: 'android',
    appVersion: '1.0.0',
    deviceName: 'Test device',
  ),
);

Future<DeviceIdentity> loadDeviceIdentity(SecureStorageService storage) async {
  var deviceId = await storage.readDeviceId();
  if (deviceId == null || deviceId.isEmpty) {
    deviceId = const Uuid().v4();
    await storage.saveDeviceId(deviceId);
  }

  String appVersion = '1.0.0';
  try {
    appVersion = (await PackageInfo.fromPlatform()).version;
  } on Object {
    // Keep the default.
  }

  final platform = Platform.isIOS ? 'ios' : 'android';
  String deviceName = platform;
  try {
    final info = DeviceInfoPlugin();
    if (Platform.isIOS) {
      final ios = await info.iosInfo;
      deviceName = ios.utsname.machine;
    } else if (Platform.isAndroid) {
      final android = await info.androidInfo;
      deviceName = '${android.manufacturer} ${android.model}';
    }
  } on Object {
    // Keep the default.
  }

  return DeviceIdentity(
    deviceId: deviceId,
    platform: platform,
    appVersion: appVersion,
    deviceName: deviceName,
  );
}
