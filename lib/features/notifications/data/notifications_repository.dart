import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/network/api_client.dart';
import 'package:futuremug_interviewer/core/utils/json_read.dart';
import 'package:futuremug_interviewer/features/notifications/domain/app_notification.dart';

/// Notification inbox (API v1 §06).
class NotificationsRepository {
  NotificationsRepository(this._api);

  final ApiClient _api;

  /// Newest first. Pass the last id you have as [beforeId] (sent as the
  /// `before` query parameter) for the next page.
  Future<NotificationPage> list({int limit = 20, int? beforeId}) async {
    final data = await _api.get(
      '/notifications',
      query: {'limit': limit, if (beforeId != null) 'before': beforeId},
    );
    return NotificationPage(
      notifications: JsonRead.listOfMaps(
        data['notifications'],
      ).map(AppNotification.fromJson).toList(growable: false),
      hasMore: JsonRead.boolean(data['has_more']),
      unread: JsonRead.intOr(data['unread']),
    );
  }

  /// Returns the new unread count.
  Future<int> markRead({List<int>? ids, bool all = false}) async {
    final data = await _api.post(
      '/notifications/read',
      body: all ? {'all': true} : {'ids': ids ?? const <int>[]},
    );
    return JsonRead.intOr(data['unread']);
  }
}

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => NotificationsRepository(ref.watch(apiClientProvider)),
);
