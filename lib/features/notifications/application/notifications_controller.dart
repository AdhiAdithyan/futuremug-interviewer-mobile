import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/features/notifications/data/notifications_repository.dart';
import 'package:futuremug_interviewer/features/notifications/domain/app_notification.dart';

class NotificationListState {
  const NotificationListState({
    required this.items,
    required this.hasMore,
    required this.unread,
    this.loadingMore = false,
  });

  final List<AppNotification> items;
  final bool hasMore;
  final int unread;
  final bool loadingMore;

  NotificationListState copyWith({
    List<AppNotification>? items,
    bool? hasMore,
    int? unread,
    bool? loadingMore,
  }) =>
      NotificationListState(
        items: items ?? this.items,
        hasMore: hasMore ?? this.hasMore,
        unread: unread ?? this.unread,
        loadingMore: loadingMore ?? this.loadingMore,
      );
}

/// Inbox feed, paged with `before_id`.
class NotificationsController extends AsyncNotifier<NotificationListState> {
  NotificationsRepository get _repo => ref.read(notificationsRepositoryProvider);

  @override
  Future<NotificationListState> build() async {
    final page = await _repo.list();
    return NotificationListState(
      items: page.notifications,
      hasMore: page.hasMore,
      unread: page.unread,
    );
  }

  Future<void> refresh() async {
    final page = await _repo.list();
    state = AsyncData(
      NotificationListState(
        items: page.notifications,
        hasMore: page.hasMore,
        unread: page.unread,
      ),
    );
  }

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null ||
        !current.hasMore ||
        current.loadingMore ||
        current.items.isEmpty) {
      return;
    }
    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final page = await _repo.list(beforeId: current.items.last.id);
      state = AsyncData(
        current.copyWith(
          items: [...current.items, ...page.notifications],
          hasMore: page.hasMore,
          unread: page.unread,
          loadingMore: false,
        ),
      );
    } on Object {
      state = AsyncData(current.copyWith(loadingMore: false));
      rethrow;
    }
  }

  Future<void> markRead(AppNotification n) async {
    if (n.read) return;
    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncData(
        current.copyWith(
          items: [
            for (final item in current.items)
              item.id == n.id ? item.copyWith(read: true) : item,
          ],
          unread: (current.unread - 1).clamp(0, 1 << 30),
        ),
      );
    }
    final unread = await _repo.markRead(ids: [n.id]);
    final latest = state.valueOrNull;
    if (latest != null) state = AsyncData(latest.copyWith(unread: unread));
  }

  Future<void> markAllRead() async {
    final unread = await _repo.markRead(all: true);
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        items: [for (final item in current.items) item.copyWith(read: true)],
        unread: unread,
      ),
    );
  }
}

final notificationsControllerProvider =
    AsyncNotifierProvider<NotificationsController, NotificationListState>(
  NotificationsController.new,
);

/// Badge count for the bottom navigation.
final unreadCountProvider = Provider<int>(
  (ref) => ref.watch(notificationsControllerProvider).valueOrNull?.unread ?? 0,
);
