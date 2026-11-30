import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/router/app_routes.dart';
import 'package:futuremug_interviewer/core/theme/app_colors.dart';
import 'package:futuremug_interviewer/core/utils/formatters.dart';
import 'package:futuremug_interviewer/features/authentication/application/auth_controller.dart';
import 'package:futuremug_interviewer/features/notifications/application/notifications_controller.dart';
import 'package:futuremug_interviewer/features/notifications/domain/app_notification.dart';
import 'package:futuremug_interviewer/shared/widgets/app_snackbar.dart';
import 'package:futuremug_interviewer/shared/widgets/app_surfaces.dart';
import 'package:futuremug_interviewer/shared/widgets/error_view.dart';
import 'package:futuremug_interviewer/shared/widgets/state_views.dart';
import 'package:go_router/go_router.dart';

/// Inbox of every visible push (API v1 §06). Tapping opens the related
/// request or interview and marks the item read.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  bool _unreadOnly = false;

  NotificationsController get _controller =>
      ref.read(notificationsControllerProvider.notifier);

  Future<void> _refresh() async {
    try {
      await _controller.refresh();
    } on Object catch (e) {
      if (mounted) AppSnackbar.showError(context, AppSnackbar.messageOf(e));
    }
  }

  Future<void> _markAll() async {
    try {
      await _controller.markAllRead();
      ref.invalidate(meProvider);
    } on Object catch (e) {
      if (mounted) AppSnackbar.showError(context, AppSnackbar.messageOf(e));
    }
  }

  void _open(AppNotification n) {
    unawaited(_controller.markRead(n).catchError((Object _) {}));
    ref.invalidate(meProvider);
    switch (n.type) {
      case NotificationType.newRequest:
      case NotificationType.requestUpdated:
        if (n.requestId != null) {
          context.push(AppRoutes.requestDetail(n.requestId!));
        }
      case NotificationType.confirmAttendance:
        if (n.interviewId != null) {
          context.push(AppRoutes.interviewDetail(n.interviewId!));
        }
      case NotificationType.requestClosed:
      case NotificationType.unknown:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(notificationsControllerProvider);
    final unread = async.valueOrNull?.unread ?? 0;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        title: PageTitle(
          title: 'Notifications',
          subtitle: unread == 0 ? 'You are all caught up' : '$unread unread',
        ),
        actions: [
          if (unread > 0)
            IconButton(
              tooltip: 'Mark all read',
              color: AppColors.primary,
              icon: const Icon(Icons.done_all_rounded),
              onPressed: _markAll,
            ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: MaxWidth(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: !_unreadOnly,
                    onSelected: (_) => setState(() => _unreadOnly = false),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  ChoiceChip(
                    label: Text(unread > 0 ? 'Unread ($unread)' : 'Unread'),
                    selected: _unreadOnly,
                    onSelected: (_) => setState(() => _unreadOnly = true),
                  ),
                ],
              ),
            ),
            Expanded(
              child: async.when(
                loading: () => const SkeletonList(height: 88),
                error: (e, _) => ErrorView(
                  error: e,
                  onRetry: () =>
                      ref.invalidate(notificationsControllerProvider),
                ),
                data: (state) {
                  final items = _unreadOnly
                      ? state.items.where((n) => !n.read).toList()
                      : state.items;
                  if (items.isEmpty) {
                    return RefreshIndicator(
                      onRefresh: _refresh,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          const SizedBox(height: 60),
                          EmptyState(
                            icon: Icons.notifications_none_rounded,
                            title: _unreadOnly
                                ? 'You are all caught up'
                                : 'No notifications yet',
                            message:
                                'New requests, new times and attendance '
                                'reminders will appear here.',
                          ),
                        ],
                      ),
                    );
                  }
                  return NotificationListener<ScrollNotification>(
                    onNotification: (n) {
                      if (n.metrics.extentAfter < 300 && state.hasMore) {
                        unawaited(
                          _controller.loadMore().catchError((Object _) {}),
                        );
                      }
                      return false;
                    },
                    child: RefreshIndicator(
                      onRefresh: _refresh,
                      child: ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        itemCount: items.length + (state.hasMore ? 1 : 0),
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.md),
                        itemBuilder: (context, i) {
                          if (i >= items.length) {
                            return const Padding(
                              padding: EdgeInsets.all(AppSpacing.lg),
                              child: Center(child: CircularProgressIndicator()),
                            );
                          }
                          return _NotificationTile(
                            notification: items[i],
                            onTap: () => _open(items[i]),
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final n = notification;
    final (icon, color) = switch (n.type) {
      NotificationType.newRequest => (
        Icons.assignment_outlined,
        AppColors.primary,
      ),
      NotificationType.requestUpdated => (Icons.update, AppColors.warning),
      NotificationType.confirmAttendance => (
        Icons.how_to_reg_outlined,
        AppColors.success,
      ),
      _ => (Icons.notifications_outlined, AppColors.textSecondary),
    };

    return Semantics(
      label: '${n.read ? '' : 'Unread. '}${n.title}. ${n.body}',
      button: true,
      excludeSemantics: true,
      child: AppCard(
        onTap: onTap,
        color: n.read ? AppColors.surface : AppColors.primarySoft,
        border: n.read
            ? null
            : Border.all(color: AppColors.primary.withValues(alpha: 0.18)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconTile(
              icon: icon,
              color: color,
              size: 44,
              background: n.read ? null : Colors.white,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          n.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: n.read
                                ? FontWeight.w600
                                : FontWeight.w800,
                            height: 1.3,
                          ),
                        ),
                      ),
                      if (!n.read)
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(left: 8, top: 6),
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    n.body,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.35,
                    ),
                  ),
                  if (n.createdAt != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        const Icon(
                          Icons.schedule_rounded,
                          size: 14,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            Fmt.ago(n.createdAt!),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
