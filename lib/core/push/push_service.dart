import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/logging/app_logger.dart';
import 'package:futuremug_interviewer/core/utils/json_read.dart';
import 'package:futuremug_interviewer/features/notifications/domain/app_notification.dart';

/// A push the app should react to (opened, or arrived in the foreground).
class PushEvent {
  const PushEvent({
    required this.type,
    required this.data,
    required this.opened,
  });

  final NotificationType type;
  final Map<String, dynamic> data;

  /// True when the panel tapped the notification.
  final bool opened;

  int? get requestId => JsonRead.intOrNull(data['request_id']);
  int? get interviewId => JsonRead.intOrNull(data['interview_id']);
}

/// Whether Firebase started (false in mock mode or before the futuremug
/// Firebase files are added). Set in `main.dart`.
final firebaseReadyProvider = Provider<bool>((ref) => false);

/// Firebase Cloud Messaging wiring (API v1 §03):
/// * permission (Android 13+ / iOS) and the `panel_alerts` channel
/// * token for login, plus `onTokenRefresh`
/// * visible pushes shown while the app is open; taps routed by `data.type`
/// * silent `request_closed` removes the request from the list
class PushService {
  PushService({required this.enabled});

  final bool enabled;

  static const channelId = 'panel_alerts';
  static const _channel = AndroidNotificationChannel(
    channelId,
    'Interview alerts',
    description: 'New requests, new times and attendance confirmations',
    importance: Importance.high,
  );

  final _events = StreamController<PushEvent>.broadcast();
  final _local = FlutterLocalNotificationsPlugin();
  bool _started = false;

  /// Pushes for the app to handle (navigation, list refresh).
  Stream<PushEvent> get events => _events.stream;

  /// Called whenever Firebase issues a new token (send it to the server).
  void Function(String token)? onTokenRefresh;

  Future<void> start() async {
    if (!enabled || _started) return;
    _started = true;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      // iOS only: let the OS show the banner while the app is open. A local
      // notification can't do it, because firebase_messaging owns the
      // notification-center delegate and presents locals with these same
      // options. Android ignores these and gets a local notification below.
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      await _local.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload == null) return;
          final data = jsonDecode(payload);
          if (data is Map<String, dynamic>) _emit(data, opened: true);
        },
      );
      if (Platform.isAndroid) {
        await _local
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.createNotificationChannel(_channel);
      }

      messaging.onTokenRefresh.listen((token) => onTokenRefresh?.call(token));
      FirebaseMessaging.onMessage.listen(_onForeground);
      FirebaseMessaging.onMessageOpenedApp.listen(
        (m) => _emit(m.data, opened: true),
      );
      if (kDebugMode) {
        // Lets developers send a test push from the Firebase console.
        unawaited(
          currentToken().then((t) => debugPrint('[push] FCM token: $t')),
        );
      }

      final initial = await messaging.getInitialMessage();
      if (initial != null) {
        // Let the router finish its first build first.
        Future<void>.delayed(
          const Duration(milliseconds: 600),
          () => _emit(initial.data, opened: true),
        );
      }
    } on Object catch (error, stackTrace) {
      AppLogger.error('Push setup failed', error, stackTrace);
    }
  }

  /// The FCM token, or null when push is unavailable.
  Future<String?> currentToken() async {
    if (!enabled) return null;
    try {
      if (Platform.isIOS) {
        // The APNs token must exist before FCM can issue one, and it arrives
        // asynchronously after launch, so wait briefly for it.
        String? apns;
        for (var i = 0; i < 20 && apns == null; i++) {
          apns = await FirebaseMessaging.instance.getAPNSToken();
          if (apns == null) {
            await Future<void>.delayed(const Duration(milliseconds: 500));
          }
        }
        if (apns == null) {
          AppLogger.warning('No APNs token after 10s; push is unavailable');
          return null;
        }
      }
      return await FirebaseMessaging.instance.getToken();
    } on Object catch (error) {
      AppLogger.warning('Could not get FCM token: $error');
      return null;
    }
  }

  void _onForeground(RemoteMessage message) {
    final type = NotificationType.parse(message.data['type']);
    final notification = message.notification;
    if (Platform.isAndroid &&
        type != NotificationType.requestClosed &&
        notification != null) {
      final requestId = JsonRead.intOrNull(message.data['request_id']);
      unawaited(
        _local.show(
          _localId(message.data),
          notification.title,
          notification.body,
          NotificationDetails(
            android: AndroidNotificationDetails(
              channelId,
              'Interview alerts',
              importance: Importance.high,
              priority: Priority.high,
              tag: requestId == null ? null : _requestTag(requestId),
            ),
            iOS: const DarwinNotificationDetails(),
          ),
          payload: jsonEncode(message.data),
        ),
      );
    }
    _emit(message.data, opened: false);
  }

  /// A stable local id, so a later push about the same request replaces
  /// (and `request_closed` can dismiss) the earlier one.
  static int _localId(Map<String, dynamic> data) =>
      JsonRead.intOrNull(data['request_id']) ??
      JsonRead.intOrNull(data['interview_id']) ??
      JsonRead.intOrNull(data['notification_id']) ??
      data.hashCode;

  static String _requestTag(int requestId) => 'request_$requestId';

  /// Removes any tray notification for [requestId] (`request_closed`,
  /// API v1.2 §03). On Android this also covers notifications the OS
  /// showed while the app was in the background, matched by tag or payload.
  Future<void> dismissForRequest(int requestId) async {
    if (!enabled) return;
    try {
      await _local.cancel(requestId, tag: _requestTag(requestId));
      if (!Platform.isAndroid) return;
      final active = await _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.getActiveNotifications();
      for (final n in active ?? const <ActiveNotification>[]) {
        final id = n.id;
        if (id == null) continue;
        if (n.tag == _requestTag(requestId) ||
            _payloadRequestId(n.payload) == requestId) {
          await _local.cancel(id, tag: n.tag);
        }
      }
    } on Object catch (error) {
      AppLogger.warning('Could not dismiss request $requestId: $error');
    }
  }

  static int? _payloadRequestId(String? payload) {
    if (payload == null) return null;
    try {
      final data = jsonDecode(payload);
      return data is Map ? JsonRead.intOrNull(data['request_id']) : null;
    } on FormatException {
      return null;
    }
  }

  void _emit(Map<String, dynamic> data, {required bool opened}) {
    _events.add(
      PushEvent(
        type: NotificationType.parse(data['type']),
        data: data,
        opened: opened,
      ),
    );
  }

  void dispose() => _events.close();
}

final pushServiceProvider = Provider<PushService>((ref) {
  final service = PushService(enabled: ref.watch(firebaseReadyProvider));
  ref.onDispose(service.dispose);
  return service;
});

/// Starts Firebase if its platform files are present. Returns false (and
/// the app runs without push) otherwise.
Future<bool> initFirebase({required bool isMock}) async {
  if (isMock) return false;
  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);
    return true;
  } on Object catch (error) {
    AppLogger.warning(
      'Firebase not configured (add google-services.json / '
      'GoogleService-Info.plist): $error',
    );
    return false;
  }
}

/// Visible pushes are shown by the OS in the background; nothing to do here.
@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {}
