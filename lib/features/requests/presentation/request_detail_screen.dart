import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/network/api_exception.dart';
import 'package:futuremug_interviewer/core/router/app_routes.dart';
import 'package:futuremug_interviewer/core/theme/app_colors.dart';
import 'package:futuremug_interviewer/core/utils/formatters.dart';
import 'package:futuremug_interviewer/features/authentication/application/auth_controller.dart';
import 'package:futuremug_interviewer/features/interviews/application/interviews_controller.dart';
import 'package:futuremug_interviewer/features/requests/application/requests_controller.dart';
import 'package:futuremug_interviewer/features/requests/data/requests_repository.dart';
import 'package:futuremug_interviewer/features/requests/domain/interview_request.dart';
import 'package:futuremug_interviewer/shared/widgets/app_snackbar.dart';
import 'package:futuremug_interviewer/shared/widgets/app_surfaces.dart';
import 'package:futuremug_interviewer/shared/widgets/detail_widgets.dart';
import 'package:futuremug_interviewer/shared/widgets/error_view.dart';
import 'package:futuremug_interviewer/shared/widgets/state_views.dart';
import 'package:go_router/go_router.dart';

/// Request detail with per-slot availability; pick a slot to accept, or
/// decline (API v1 §04). The first panel to accept wins.
class RequestDetailScreen extends ConsumerStatefulWidget {
  const RequestDetailScreen({super.key, required this.requestId});

  final int requestId;

  @override
  ConsumerState<RequestDetailScreen> createState() =>
      _RequestDetailScreenState();
}

class _RequestDetailScreenState extends ConsumerState<RequestDetailScreen> {
  String? _selectedSlot;
  bool _busy = false;

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.requests);
    }
  }

  /// The request is gone (taken, booked on the web, expired, declined).
  void _handleClosed(ApiException e) {
    ref.read(requestsControllerProvider.notifier).remove(widget.requestId);
    ref.invalidate(meProvider);
    AppSnackbar.showError(context, e.message);
    _close();
  }

  Future<void> _accept(InterviewRequest r) async {
    final slot = r.slots.where((s) => s.startRaw == _selectedSlot).firstOrNull;
    if (slot == null) return;
    final ok = await showConfirmDialog(
      context,
      title: 'Accept this interview?',
      message:
          '${r.jobTitle}\n${Fmt.day(slot.start)}, '
          '${Fmt.timeRange(slot.start, slot.end)}\n\n'
          'The interview will be booked for you straight away.',
      confirmLabel: 'Accept',
    );
    if (!ok || !mounted) return;

    setState(() => _busy = true);
    try {
      final result = await ref
          .read(requestsRepositoryProvider)
          .accept(r.requestId, slotStart: slot.startRaw);
      if (!mounted) return;
      ref.read(requestsControllerProvider.notifier).remove(r.requestId);
      ref.invalidate(meProvider);
      refreshAllInterviews(ref.invalidate);
      AppSnackbar.showInfo(context, result.message);
      final interviewId = result.interview?.interviewId;
      context.pushReplacement(
        interviewId == null
            ? AppRoutes.interviews
            : AppRoutes.interviewDetail(interviewId),
      );
    } on ConflictException catch (e) {
      if (!mounted) return;
      if (e.code == 'slot_clash') {
        AppSnackbar.showError(context, e.message);
        setState(() => _selectedSlot = null);
        ref.invalidate(requestDetailProvider(widget.requestId));
      } else {
        _handleClosed(e); // already_taken / too_late
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      AppSnackbar.showError(context, e.message);
      if (e.code == 'invalid_slot') {
        setState(() => _selectedSlot = null);
        ref.invalidate(requestDetailProvider(widget.requestId));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decline(InterviewRequest r) async {
    final reason = await showReasonSheet(
      context,
      title: 'Decline this request?',
      message:
          'It will be removed from your list. Other panels can still accept it.',
      confirmLabel: 'Decline',
    );
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(requestsRepositoryProvider)
          .decline(r.requestId, reason: reason);
      if (!mounted) return;
      ref.read(requestsControllerProvider.notifier).remove(r.requestId);
      ref.invalidate(meProvider);
      AppSnackbar.showInfo(context, 'Request declined.');
      _close();
    } on ConflictException catch (e) {
      if (mounted) _handleClosed(e);
    } on ApiException catch (e) {
      if (mounted) AppSnackbar.showError(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(requestDetailProvider(widget.requestId));

    // A closed request returns 409 already_taken: tell the panel and leave.
    ref.listen(requestDetailProvider(widget.requestId), (_, next) {
      final error = next.error;
      if (error is ConflictException || error is NotFoundException) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _handleClosed(error! as ApiException);
        });
      }
    });

    final loaded = detail.valueOrNull != null;
    return Scaffold(
      extendBodyBehindAppBar: loaded,
      appBar: AppBar(
        title: Text(loaded ? '' : 'Request details'),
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
              ref.invalidate(requestDetailProvider(widget.requestId)),
        ),
        data: (r) => _content(context, r),
      ),
      bottomNavigationBar: detail.valueOrNull == null
          ? null
          : _actions(detail.valueOrNull!),
    );
  }

  Widget _content(BuildContext context, InterviewRequest r) {
    final theme = Theme.of(context);
    final byDay = <String, List<RequestSlot>>{};
    for (final s in [...r.slots]..sort((a, b) => a.start.compareTo(b.start))) {
      byDay.putIfAbsent(Fmt.relativeDay(s.start), () => []).add(s);
    }
    final top = MediaQuery.paddingOf(context).top + kToolbarHeight;

    return RefreshIndicator(
      edgeOffset: top,
      onRefresh: () =>
          ref.refresh(requestDetailProvider(widget.requestId).future),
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
                        label: r.requestType == RequestType.reschedule
                            ? 'Reschedule request'
                            : 'New request',
                        icon: Icons.bolt_rounded,
                      ),
                      GlassPill(label: '${r.tier.label} panel'),
                      if (r.receivedAt != null)
                        GlassPill(
                          label: Fmt.ago(r.receivedAt!),
                          icon: Icons.access_time_rounded,
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    r.jobTitle,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                      height: 1.2,
                    ),
                  ),
                  if (r.candidateName.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.person_outline_rounded,
                          size: 18,
                          color: Colors.white.withValues(alpha: 0.75),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            [
                              r.candidateName,
                              if (r.experience != null) r.experience!,
                            ].join(' · '),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (r.candidateExperience != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.work_history_outlined,
                          size: 18,
                          color: Colors.white.withValues(alpha: 0.75),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Candidate experience: ${r.candidateExperience}',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      HeroStat(
                        icon: Icons.payments_outlined,
                        label: 'You earn',
                        value: Fmt.money(r.panelAmount),
                      ),
                      const SizedBox(width: 10),
                      HeroStat(
                        icon: Icons.timer_outlined,
                        label: 'Duration',
                        value: Fmt.minutes(r.durationMinutes),
                      ),
                      const SizedBox(width: 10),
                      HeroStat(
                        icon: Icons.layers_outlined,
                        label: 'Round',
                        value: r.interviewLevel == null
                            ? '—'
                            : r.totalLevels == null
                            ? 'L${r.interviewLevel}'
                            : 'L${r.interviewLevel}/${r.totalLevels}',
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
                  DetailSection(
                    title: 'Pick a time',
                    icon: Icons.event_available_rounded,
                    children: [
                      if (r.slots.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            'No times are available for this request.',
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      for (final entry in byDay.entries) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            entry.key,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        for (final slot in entry.value)
                          _SlotTile(
                            slot: slot,
                            selected: _selectedSlot == slot.startRaw,
                            onTap: slot.isSelectable && !_busy
                                ? () => setState(
                                    () => _selectedSlot = slot.startRaw,
                                  )
                                : null,
                          ),
                        const SizedBox(height: 4),
                      ],
                      const _SlotLegend(),
                    ],
                  ),
                  if (r.hasBriefing || r.jdUrl != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    BriefingSection(
                      comments: r.commentsToInterviewer,
                      instructions: r.interviewerInstructions,
                      jdUrl: r.jdUrl,
                      briefingVideoUrl: r.briefingVideoUrl,
                      referenceUrl: r.referenceUrl,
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

  Widget _actions(InterviewRequest r) {
    return BottomActionBar(
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: BorderSide(
                  color: AppColors.error.withValues(alpha: 0.35),
                ),
                minimumSize: const Size.fromHeight(54),
              ),
              onPressed: _busy ? null : () => _decline(r),
              child: const Text('Decline'),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            flex: 2,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
              ),
              onPressed: _busy || _selectedSlot == null
                  ? null
                  : () => _accept(r),
              icon: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_circle_outline_rounded),
              label: Text(_selectedSlot == null ? 'Select a time' : 'Accept'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SlotLegend extends StatelessWidget {
  const _SlotLegend();

  @override
  Widget build(BuildContext context) {
    Widget dot(Color c, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Wrap(
        spacing: 16,
        runSpacing: 6,
        children: [
          dot(AppColors.success, 'Available'),
          dot(AppColors.primary, 'Selected'),
          dot(AppColors.textMuted, 'Clash / unavailable'),
        ],
      ),
    );
  }
}

class _SlotTile extends StatelessWidget {
  const _SlotTile({
    required this.slot,
    required this.selected,
    required this.onTap,
  });

  final RequestSlot slot;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final available = slot.isSelectable;
    final border = selected
        ? AppColors.primary
        : available
        ? AppColors.success.withValues(alpha: 0.35)
        : AppColors.border;
    final bg = selected
        ? AppColors.primarySoft
        : available
        ? AppColors.surface
        : AppColors.neutralContainer;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Semantics(
        button: available,
        selected: selected,
        enabled: available,
        child: Material(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            side: BorderSide(color: border, width: selected ? 2 : 1),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : available
                        ? Icons.radio_button_unchecked
                        : Icons.block,
                    color: selected
                        ? AppColors.primary
                        : available
                        ? AppColors.success
                        : AppColors.textSecondary,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          Fmt.timeRange(slot.start, slot.end),
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: available
                                    ? null
                                    : AppColors.textSecondary,
                              ),
                        ),
                        if (slot.clash != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            slot.clash!,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: AppColors.error),
                          ),
                        ] else if (!available) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Not available',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
