import 'package:flutter/material.dart';
import 'package:futuremug_interviewer/core/theme/app_colors.dart';
import 'package:futuremug_interviewer/core/utils/formatters.dart';
import 'package:futuremug_interviewer/features/requests/domain/interview_request.dart';
import 'package:futuremug_interviewer/shared/widgets/app_surfaces.dart';
import 'package:futuremug_interviewer/shared/widgets/status_chip.dart';

class RequestCard extends StatelessWidget {
  const RequestCard({super.key, required this.request, required this.onTap});

  final InterviewRequest request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = request;
    final first = r.earliestSlot;
    final isNew =
        r.receivedAt != null &&
        DateTime.now().difference(r.receivedAt!).inHours < 2;
    final accent = r.requestType == RequestType.reschedule
        ? AppColors.warning
        : AppColors.primary;
    final subtitle = [
      if (r.candidateName.isNotEmpty) r.candidateName,
      if (r.experience != null && r.experience!.isNotEmpty) r.experience!,
    ].join(' · ');
    final slotText = first == null
        ? 'No times listed'
        : '${Fmt.relativeDay(first)}, ${Fmt.time(first)}';
    final moreSlots = r.slots.length > 1 ? r.slots.length - 1 : 0;

    return Semantics(
      button: true,
      label: '${r.jobTitle} request, ${Fmt.money(r.panelAmount)}',
      child: AppCard(
        onTap: onTap,
        padding: EdgeInsets.zero,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 5, color: accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          IconTile(
                            icon: Icons.work_outline_rounded,
                            color: accent,
                            size: 44,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.jobTitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium,
                                ),
                                if (subtitle.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          _AmountPill(amount: r.panelAmount),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (isNew)
                            const StatusChip(
                              label: 'New',
                              tone: ChipTone.success,
                              icon: Icons.fiber_new_rounded,
                            ),
                          StatusChip(
                            label: r.requestType.label,
                            tone: r.requestType == RequestType.reschedule
                                ? ChipTone.warning
                                : ChipTone.info,
                          ),
                          if (r.levelLabel != null)
                            StatusChip(
                              label: r.levelLabel!,
                              icon: Icons.layers_outlined,
                            ),
                          StatusChip(
                            label: Fmt.minutes(r.durationMinutes),
                            icon: Icons.timer_outlined,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.neutralContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.event_rounded,
                              size: 18,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                slotText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (moreSlots > 0) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primarySoft,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '+$moreSlots more',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                              color: AppColors.primary,
                            ),
                          ],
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

class _AmountPill extends StatelessWidget {
  const _AmountPill({required this.amount});

  final double? amount;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: AppColors.successContainer,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      Fmt.money(amount),
      maxLines: 1,
      softWrap: false,
      style: const TextStyle(
        color: AppColors.success,
        fontSize: 14,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}
