import 'package:flutter/material.dart';
import 'package:futuremug_interviewer/core/theme/app_colors.dart';
import 'package:futuremug_interviewer/core/utils/formatters.dart';
import 'package:futuremug_interviewer/features/interviews/domain/interview.dart';
import 'package:futuremug_interviewer/shared/widgets/app_surfaces.dart';
import 'package:futuremug_interviewer/shared/widgets/status_chip.dart';

/// Status chip from `status` / `status_label`.
class InterviewStatusChip extends StatelessWidget {
  const InterviewStatusChip({super.key, required this.interview});

  final Interview interview;

  @override
  Widget build(BuildContext context) {
    final (tone, icon) = switch (interview.status) {
      InterviewStatus.scheduled => (ChipTone.primary, Icons.event),
      InterviewStatus.rescheduled => (ChipTone.warning, Icons.update),
      InterviewStatus.completed => (ChipTone.neutral, Icons.done_all),
      InterviewStatus.cancelled => (ChipTone.danger, Icons.close),
      InterviewStatus.unknown => (ChipTone.neutral, Icons.info_outline),
    };
    return StatusChip(label: interview.statusLabel, tone: tone, icon: icon);
  }
}

/// Confirmation answer chip (only meaningful while the interview is open).
class ConfirmationChip extends StatelessWidget {
  const ConfirmationChip({super.key, required this.interview});

  final Interview interview;

  @override
  Widget build(BuildContext context) {
    return switch (interview.confirmation) {
      AttendanceAnswer.confirmed => const StatusChip(
        label: 'Confirmed',
        tone: ChipTone.success,
        icon: Icons.check_circle_outline,
      ),
      AttendanceAnswer.unavailable => const StatusChip(
        label: "Can't join",
        tone: ChipTone.danger,
        icon: Icons.event_busy,
      ),
      null when interview.canConfirm => const StatusChip(
        label: 'Confirmation pending',
        tone: ChipTone.warning,
        icon: Icons.schedule,
      ),
      null => const SizedBox.shrink(),
    };
  }
}

class InterviewCard extends StatelessWidget {
  const InterviewCard({
    super.key,
    required this.interview,
    required this.onTap,
  });

  final Interview interview;
  final VoidCallback onTap;

  Color get _accent => switch (interview.status) {
    InterviewStatus.scheduled => AppColors.primary,
    InterviewStatus.rescheduled => AppColors.warning,
    InterviewStatus.completed => AppColors.success,
    InterviewStatus.cancelled => AppColors.error,
    InterviewStatus.unknown => AppColors.textMuted,
  };

  bool get _isOpen =>
      interview.status != InterviewStatus.completed &&
      interview.status != InterviewStatus.cancelled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final i = interview;
    final countdown = _isOpen ? _countdown(i.start, i.end) : null;
    final dimmed = i.status == InterviewStatus.cancelled;

    return Semantics(
      button: true,
      label: '${i.jobTitle} interview, ${i.statusLabel}',
      child: AppCard(
        onTap: onTap,
        padding: EdgeInsets.zero,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 5, color: _accent),
              Expanded(
                child: Opacity(
                  opacity: dimmed ? 0.65 : 1,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _DateBadge(date: i.start),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    i.jobTitle,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                          decoration: dimmed
                                              ? TextDecoration.lineThrough
                                              : null,
                                        ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      if (i.candidateName.isNotEmpty) ...[
                                        const Icon(
                                          Icons.person_outline_rounded,
                                          size: 15,
                                          color: AppColors.textSecondary,
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            i.candidateName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  color:
                                                      AppColors.textSecondary,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                      ],
                                      Text(
                                        '#${i.interviewId}',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: AppColors.textMuted,
                                            ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.textMuted,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.neutralContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.schedule_rounded,
                                size: 17,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  i.start == null
                                      ? 'Time not set'
                                      : i.end == null
                                      ? Fmt.time(i.start!)
                                      : Fmt.timeRange(i.start!, i.end!),
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (countdown != null) countdown,
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            InterviewStatusChip(interview: i),
                            if (_isOpen) ConfirmationChip(interview: i),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// "Live now" while running, "in 25 min" / "in 3 h" when starting today.
  static Widget? _countdown(DateTime? start, DateTime? end) {
    if (start == null) return null;
    final now = DateTime.now();
    final s = start.toLocal();
    final e = end?.toLocal();
    final live = !now.isBefore(s) && (e == null ? false : now.isBefore(e));
    if (live) {
      return const _CountdownPill(label: 'Live now', color: AppColors.success);
    }
    final diff = s.difference(now);
    if (diff.isNegative || !DateUtils.isSameDay(s, now)) return null;
    final label = diff.inMinutes < 60
        ? 'in ${diff.inMinutes < 1 ? 1 : diff.inMinutes} min'
        : 'in ${diff.inHours} h';
    return _CountdownPill(label: label, color: AppColors.primary);
  }
}

class _CountdownPill extends StatelessWidget {
  const _CountdownPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(40),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: color,
        fontSize: 11.5,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _DateBadge extends StatelessWidget {
  const _DateBadge({required this.date});

  final DateTime? date;

  @override
  Widget build(BuildContext context) {
    final local = date?.toLocal();
    const months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    const weekdays = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    final isToday = local != null && DateUtils.isSameDay(local, DateTime.now());
    final fgSoft = isToday ? Colors.white70 : AppColors.primary;
    return Container(
      width: 54,
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        gradient: isToday ? AppColors.primaryGradient : null,
        color: isToday ? null : AppColors.primarySoft,
        borderRadius: BorderRadius.circular(14),
        boxShadow: isToday ? AppColors.raisedShadow : null,
      ),
      child: Column(
        children: [
          Text(
            local == null ? '--' : weekdays[local.weekday - 1],
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: fgSoft,
            ),
          ),
          Text(
            local == null ? '--' : '${local.day}',
            style: TextStyle(
              fontSize: 21,
              height: 1.15,
              fontWeight: FontWeight.w800,
              color: isToday ? Colors.white : AppColors.onPrimaryContainer,
            ),
          ),
          Text(
            local == null ? '' : months[local.month - 1],
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: fgSoft,
            ),
          ),
        ],
      ),
    );
  }
}
