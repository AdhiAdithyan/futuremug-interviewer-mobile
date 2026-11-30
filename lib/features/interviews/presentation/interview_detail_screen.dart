import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/network/api_exception.dart';
import 'package:futuremug_interviewer/core/theme/app_colors.dart';
import 'package:futuremug_interviewer/core/utils/formatters.dart';
import 'package:futuremug_interviewer/core/utils/link_opener.dart';
import 'package:futuremug_interviewer/features/interviews/application/interviews_controller.dart';
import 'package:futuremug_interviewer/features/interviews/data/interviews_repository.dart';
import 'package:futuremug_interviewer/features/interviews/domain/interview.dart';
import 'package:futuremug_interviewer/shared/widgets/app_snackbar.dart';
import 'package:futuremug_interviewer/shared/widgets/app_surfaces.dart';
import 'package:futuremug_interviewer/shared/widgets/detail_widgets.dart';
import 'package:futuremug_interviewer/shared/widgets/error_view.dart';
import 'package:futuremug_interviewer/shared/widgets/state_views.dart';

/// Interview detail with Confirm / Can't join and Join (API v1 §05).
class InterviewDetailScreen extends ConsumerStatefulWidget {
  const InterviewDetailScreen({super.key, required this.interviewId});

  final int interviewId;

  @override
  ConsumerState<InterviewDetailScreen> createState() =>
      _InterviewDetailScreenState();
}

class _InterviewDetailScreenState extends ConsumerState<InterviewDetailScreen> {
  bool _busy = false;

  Future<void> _respond(AttendanceAnswer answer) async {
    String? reason;
    if (answer == AttendanceAnswer.unavailable) {
      reason = await showReasonSheet(
        context,
        title: "Can't join this interview?",
        message:
            'The coordinator will be alerted at once to arrange another '
            'panel. You can change your answer later.',
        confirmLabel: "Can't join",
      );
      if (reason == null || !mounted) return;
    }

    setState(() => _busy = true);
    try {
      final message = await ref
          .read(interviewsRepositoryProvider)
          .respond(widget.interviewId, answer: answer, reason: reason);
      if (!mounted) return;
      AppSnackbar.showInfo(context, message);
      refreshAllInterviews(ref.invalidate);
    } on ApiException catch (e) {
      if (!mounted) return;
      AppSnackbar.showError(context, e.message);
      if (e is ConflictException) refreshAllInterviews(ref.invalidate);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _join(Interview i) async {
    final go = await showConfirmDialog(
      context,
      title: 'Join interview?',
      message:
          'The interview opens in your browser. Allow camera and '
          'microphone access when asked.',
      confirmLabel: 'Open',
    );
    if (!go || !mounted) return;
    final ok = await LinkOpener.openExternal(i.joinUrl);
    if (!ok && mounted) {
      AppSnackbar.showError(context, 'Unable to open the interview link.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(interviewDetailProvider(widget.interviewId));
    final loaded = detail.valueOrNull != null;
    return Scaffold(
      extendBodyBehindAppBar: loaded,
      appBar: AppBar(
        title: Text(loaded ? '' : 'Interview details'),
        backgroundColor: loaded ? Colors.transparent : null,
        foregroundColor: loaded ? Colors.white : null,
        systemOverlayStyle: loaded
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      body: detail.when(
        loading: () => const SkeletonList(count: 3, height: 150),
        error: (e, _) => ErrorView(
          error: e,
          onRetry: () =>
              ref.invalidate(interviewDetailProvider(widget.interviewId)),
        ),
        data: (i) => _content(context, i),
      ),
      bottomNavigationBar: detail.valueOrNull == null
          ? null
          : _actions(detail.valueOrNull!),
    );
  }

  Widget _content(BuildContext context, Interview i) {
    final isOpen =
        i.status != InterviewStatus.completed &&
        i.status != InterviewStatus.cancelled;
    final top = MediaQuery.paddingOf(context).top + kToolbarHeight;

    return RefreshIndicator(
      edgeOffset: top,
      onRefresh: () =>
          ref.refresh(interviewDetailProvider(widget.interviewId).future),
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          GradientHeader(
            padding: EdgeInsets.fromLTRB(20, top + 4, 20, 24),
            child: MaxWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      GlassPill(
                        label: i.statusLabel,
                        icon: Icons.event_rounded,
                      ),
                      GlassPill(label: '#${i.interviewId}'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    i.jobTitle,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
                  ),
                  if (i.candidateName.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'with ${i.candidateName}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      HeroStat(
                        icon: Icons.calendar_today_rounded,
                        label: i.start == null ? 'Date' : Fmt.dayYear(i.start!),
                        value: i.start == null
                            ? '—'
                            : Fmt.relativeDay(i.start!),
                      ),
                      const SizedBox(width: 10),
                      HeroStat(
                        icon: Icons.schedule_rounded,
                        label: i.end == null || i.start == null
                            ? 'Time'
                            : 'to ${Fmt.time(i.end!)}',
                        value: i.start == null ? '—' : Fmt.time(i.start!),
                      ),
                      const SizedBox(width: 10),
                      HeroStat(
                        icon: Icons.payments_outlined,
                        label: 'You earn',
                        value: Fmt.money(i.panelAmount),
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
                  if (isOpen) ...[
                    _AttendanceCard(interview: i),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  DetailSection(
                    title: 'Interview',
                    icon: Icons.info_outline_rounded,
                    children: [
                      if (i.candidateName.isNotEmpty)
                        InfoRow(
                          icon: Icons.person_outline_rounded,
                          label: 'Candidate',
                          value: i.candidateName,
                        ),
                      if (i.interviewLevel != null)
                        InfoRow(
                          icon: Icons.layers_outlined,
                          color: AppColors.violet,
                          label: 'Round',
                          value: 'Level ${i.interviewLevel}',
                        ),
                      InfoRow(
                        icon: Icons.videocam_outlined,
                        color: AppColors.accent,
                        label: 'Joining',
                        value: i.joinUrl != null
                            ? 'Opens in your browser'
                            : 'Link available once scheduled',
                      ),
                    ],
                  ),
                  if (i.hasBriefing || i.jdUrl != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    BriefingSection(
                      comments: i.commentsToInterviewer,
                      instructions: i.interviewerInstructions,
                      jdUrl: i.jdUrl,
                      briefingVideoUrl: i.briefingVideoUrl,
                      referenceUrl: i.referenceUrl,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget? _actions(Interview i) {
    final showConfirm = i.canConfirm;
    final showJoin = i.joinUrl != null;
    if (!showConfirm && !showJoin) return null;

    return BottomActionBar(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showConfirm)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed:
                        _busy || i.confirmation == AttendanceAnswer.unavailable
                        ? null
                        : () => _respond(AttendanceAnswer.unavailable),
                    icon: const Icon(Icons.event_busy),
                    label: const Text("Can't join"),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.success,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed:
                        _busy || i.confirmation == AttendanceAnswer.confirmed
                        ? null
                        : () => _respond(AttendanceAnswer.confirmed),
                    icon: const Icon(Icons.check),
                    label: Text(
                      i.confirmation == AttendanceAnswer.confirmed
                          ? 'Confirmed'
                          : 'Confirm',
                    ),
                  ),
                ),
              ],
            ),
          if (showConfirm && showJoin) const SizedBox(height: AppSpacing.md),
          if (showJoin)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: _busy ? null : () => _join(i),
              icon: const Icon(Icons.videocam_outlined),
              label: const Text('Join interview'),
            ),
        ],
      ),
    );
  }
}

/// Attendance status, explained in one card.
class _AttendanceCard extends StatelessWidget {
  const _AttendanceCard({required this.interview});

  final Interview interview;

  @override
  Widget build(BuildContext context) {
    final i = interview;
    final (icon, color, title, text) = switch (i.confirmation) {
      AttendanceAnswer.confirmed => (
        Icons.check_circle_rounded,
        AppColors.success,
        'Attendance confirmed',
        'Thanks! Join a few minutes before the start time.',
      ),
      AttendanceAnswer.unavailable => (
        Icons.event_busy_rounded,
        AppColors.error,
        "You can't join",
        'The coordinator has been told. You can still change your answer.',
      ),
      null when i.canConfirm => (
        Icons.notifications_active_rounded,
        AppColors.warning,
        'Please confirm',
        'Let the coordinator know whether you can attend.',
      ),
      null => (
        Icons.info_outline_rounded,
        AppColors.textSecondary,
        'Confirmation closed',
        'Confirmation is no longer open for this interview.',
      ),
    };
    final theme = Theme.of(context);
    return AppCard(
      color: color.withValues(alpha: 0.06),
      border: Border.all(color: color.withValues(alpha: 0.25)),
      child: Row(
        children: [
          IconTile(
            icon: icon,
            color: color,
            size: 46,
            background: Colors.white,
          ),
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
