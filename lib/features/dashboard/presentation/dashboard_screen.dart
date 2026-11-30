import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/router/app_routes.dart';
import 'package:futuremug_interviewer/core/theme/app_colors.dart';
import 'package:futuremug_interviewer/core/utils/formatters.dart';
import 'package:futuremug_interviewer/features/authentication/application/auth_controller.dart';
import 'package:futuremug_interviewer/features/authentication/domain/auth_state.dart';
import 'package:futuremug_interviewer/features/interviews/application/interviews_controller.dart';
import 'package:futuremug_interviewer/features/interviews/domain/interview.dart';
import 'package:futuremug_interviewer/features/interviews/presentation/interview_widgets.dart';
import 'package:futuremug_interviewer/features/notifications/application/notifications_controller.dart';
import 'package:futuremug_interviewer/features/requests/application/requests_controller.dart';
import 'package:futuremug_interviewer/features/requests/presentation/request_card.dart';
import 'package:futuremug_interviewer/shared/widgets/app_surfaces.dart';
import 'package:futuremug_interviewer/shared/widgets/detail_widgets.dart';
import 'package:futuremug_interviewer/shared/widgets/state_views.dart';
import 'package:go_router/go_router.dart';

/// Overview: greeting and counts in a gradient hero, the next interview,
/// then upcoming interviews and the newest requests.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref
      ..invalidate(meProvider)
      ..invalidate(requestsControllerProvider)
      ..invalidate(notificationsControllerProvider);
    refreshAllInterviews(ref.invalidate);
    try {
      await ref.read(meProvider.future);
    } on Object {
      // Each section shows its own state.
    }
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Log out?',
      message: 'You will stop getting interview notifications on this phone.',
      confirmLabel: 'Log out',
      destructive: true,
    );
    if (ok) await ref.read(authControllerProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final auth = ref.watch(authControllerProvider);
    final me = ref.watch(meProvider);
    final panel =
        me.valueOrNull?.panel ?? (auth is Authenticated ? auth.panel : null);
    final requests = ref.watch(requestsControllerProvider);
    final today = ref.watch(
      interviewsControllerProvider(InterviewFilter.today),
    );
    final upcoming = ref.watch(
      interviewsControllerProvider(InterviewFilter.upcoming),
    );
    final unread = ref.watch(unreadCountProvider);

    final openCount =
        requests.valueOrNull?.length ?? me.valueOrNull?.openRequests;
    final todayCount = today.valueOrNull?.items.length;
    final pendingConfirm = upcoming.valueOrNull?.items
        .where((i) => i.canConfirm && i.confirmation == null)
        .length;
    final active = (upcoming.valueOrNull?.items ?? const <Interview>[])
        .where((i) => i.status != InterviewStatus.cancelled)
        .toList();
    final next = active.isEmpty ? null : active.first;
    final later = active.skip(1).take(3).toList();
    final latestRequests = (requests.valueOrNull ?? const []).take(2).toList();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: RefreshIndicator(
          onRefresh: () => _refresh(ref),
          edgeOffset: MediaQuery.paddingOf(context).top,
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              GradientHeader(
                padding: EdgeInsets.fromLTRB(
                  20,
                  MediaQuery.paddingOf(context).top + 16,
                  20,
                  28,
                ),
                child: MaxWidth(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () => context.go(AppRoutes.profile),
                            child: InitialsAvatar(
                              initials: panel?.initials ?? '',
                              size: 50,
                              onDark: true,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${Fmt.greeting()} 👋',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.75),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  panel?.displayName ?? 'Welcome',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _HeaderIconButton(
                            icon: Icons.notifications_none_rounded,
                            badge: unread,
                            tooltip: 'Notifications',
                            onTap: () => context.go(AppRoutes.notifications),
                          ),
                          const SizedBox(width: 8),
                          _HeaderIconButton(
                            icon: Icons.settings_outlined,
                            tooltip: 'Settings',
                            onTap: () => context.push(AppRoutes.settings),
                          ),
                          const SizedBox(width: 8),
                          _HeaderIconButton(
                            icon: Icons.logout_rounded,
                            tooltip: 'Log out',
                            onTap: () => _confirmLogout(context, ref),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          GlassPill(
                            label: Fmt.dayYear(DateTime.now()),
                            icon: Icons.calendar_today_rounded,
                          ),
                          if (panel != null)
                            GlassPill(
                              label: panel.verified
                                  ? 'Verified panel'
                                  : 'Verification pending',
                              icon: panel.verified
                                  ? Icons.verified_rounded
                                  : Icons.hourglass_top_rounded,
                            ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      Row(
                        children: [
                          _HeroStat(
                            value: openCount,
                            label: 'Open\nrequests',
                            icon: Icons.inbox_rounded,
                            onTap: () => context.go(AppRoutes.requests),
                          ),
                          const SizedBox(width: 10),
                          _HeroStat(
                            value: todayCount,
                            label: "Today's\ninterviews",
                            icon: Icons.today_rounded,
                            onTap: () => context.go(AppRoutes.interviews),
                          ),
                          const SizedBox(width: 10),
                          _HeroStat(
                            value: pendingConfirm,
                            label: 'Awaiting\nconfirmation',
                            icon: Icons.pending_actions_rounded,
                            highlight: (pendingConfirm ?? 0) > 0,
                            onTap: () => context.go(AppRoutes.interviews),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              MaxWidth(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (panel != null && !panel.verified) ...[
                        const InfoBanner(
                          icon: Icons.verified_outlined,
                          message:
                              'Your profile is awaiting verification. '
                              'Requests start once futuremug verifies you.',
                          color: AppColors.info,
                          background: AppColors.infoContainer,
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      if (me.valueOrNull?.pushEnabled == false) ...[
                        InfoBanner(
                          icon: Icons.notifications_off_outlined,
                          message:
                              'Notifications are off. You may miss new requests.',
                          actionLabel: 'Turn on',
                          onAction: () => context.push(AppRoutes.settings),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      const SectionTitle(title: 'Next interview'),
                      if (upcoming.isLoading && !upcoming.hasValue)
                        const _LoadingCard()
                      else if (next == null)
                        const _EmptyCard(
                          icon: Icons.event_available_rounded,
                          title: 'Nothing scheduled',
                          text: 'Accept a request to book your next interview.',
                        )
                      else
                        _NextInterviewCard(
                          interview: next,
                          onTap: () => context.push(
                            AppRoutes.interviewDetail(next.interviewId),
                          ),
                        ),
                      if (later.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xl),
                        SectionTitle(
                          title: 'Coming up',
                          action: 'See all',
                          onAction: () => context.go(AppRoutes.interviews),
                        ),
                        for (final i in later) ...[
                          InterviewCard(
                            interview: i,
                            onTap: () => context.push(
                              AppRoutes.interviewDetail(i.interviewId),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                      ],
                      const SizedBox(height: AppSpacing.xl),
                      SectionTitle(
                        title: 'New requests',
                        action: 'See all',
                        onAction: () => context.go(AppRoutes.requests),
                      ),
                      if (requests.isLoading && !requests.hasValue)
                        const _LoadingCard()
                      else if (latestRequests.isEmpty)
                        const _EmptyCard(
                          icon: Icons.inbox_rounded,
                          title: 'No open requests',
                          text: "We'll notify you when a new one arrives.",
                        )
                      else
                        for (final r in latestRequests) ...[
                          RequestCard(
                            request: r,
                            onTap: () => context.push(
                              AppRoutes.requestDetail(r.requestId),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                      Text(
                        'Pull down to refresh',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.badge = 0,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  final int badge;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: Colors.white.withValues(alpha: 0.12),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 46,
          height: 46,
          child: Badge(
            isLabelVisible: badge > 0,
            label: Text('$badge'),
            offset: const Offset(-6, 6),
            alignment: AlignmentDirectional.topEnd,
            child: Center(child: Icon(icon, color: Colors.white)),
          ),
        ),
      ),
    ),
  );
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.value,
    required this.label,
    required this.icon,
    required this.onTap,
    this.highlight = false,
  });

  final int? value;
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Material(
      color: highlight
          ? AppColors.warning.withValues(alpha: 0.22)
          : Colors.white.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: highlight
                  ? AppColors.warning.withValues(alpha: 0.5)
                  : Colors.white.withValues(alpha: 0.14),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                size: 20,
                color: highlight ? AppColors.warning : Colors.white70,
              ),
              const SizedBox(height: 10),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: (value ?? 0).toDouble()),
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => Text(
                  value == null ? '–' : '${v.round()}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontSize: 11.5,
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Highlighted card for the soonest interview.
class _NextInterviewCard extends StatelessWidget {
  const _NextInterviewCard({required this.interview, required this.onTap});

  final Interview interview;
  final VoidCallback onTap;

  String _countdown(DateTime start) {
    final diff = start.difference(DateTime.now());
    if (diff.isNegative) return 'In progress';
    if (diff.inMinutes < 60) return 'Starts in ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'Starts in ${diff.inHours} h';
    return 'In ${diff.inDays} day${diff.inDays == 1 ? '' : 's'}';
  }

  @override
  Widget build(BuildContext context) {
    final i = interview;
    final theme = Theme.of(context);
    final needsConfirm = i.canConfirm && i.confirmation == null;
    return AppCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      radius: AppSpacing.radiusCard,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            decoration: const BoxDecoration(
              gradient: AppColors.primaryGradient,
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.schedule_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    i.start == null ? 'Scheduled' : _countdown(i.start!),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (i.start != null)
                  Text(
                    '${Fmt.relativeDay(i.start!)} · ${Fmt.time(i.start!)}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const IconTile(
                      icon: Icons.work_outline_rounded,
                      color: AppColors.primary,
                      size: 46,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            i.jobTitle,
                            style: theme.textTheme.titleMedium,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (i.candidateName.isNotEmpty)
                            Text(
                              'with ${i.candidateName}',
                              style: theme.textTheme.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          if (i.confirmation != null || i.canConfirm) ...[
                            const SizedBox(height: 8),
                            ConfirmationChip(interview: i),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: onTap,
                        style: needsConfirm
                            ? FilledButton.styleFrom(
                                backgroundColor: AppColors.warning,
                              )
                            : null,
                        icon: Icon(
                          needsConfirm
                              ? Icons.how_to_reg_rounded
                              : i.joinUrl != null
                              ? Icons.videocam_rounded
                              : Icons.visibility_outlined,
                          size: 20,
                        ),
                        label: Text(
                          needsConfirm
                              ? 'Confirm attendance'
                              : i.joinUrl != null
                              ? 'Open & join'
                              : 'View details',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) => const AppCard(
    padding: EdgeInsets.all(AppSpacing.xxl),
    child: Center(child: CircularProgressIndicator()),
  );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          IconTile(icon: icon, color: AppColors.textMuted, size: 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(text, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
