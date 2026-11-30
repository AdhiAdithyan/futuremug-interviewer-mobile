import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/router/app_routes.dart';
import 'package:futuremug_interviewer/core/theme/app_colors.dart';
import 'package:futuremug_interviewer/features/requests/application/requests_controller.dart';
import 'package:futuremug_interviewer/features/requests/domain/interview_request.dart';
import 'package:futuremug_interviewer/features/requests/presentation/request_card.dart';
import 'package:futuremug_interviewer/shared/widgets/app_snackbar.dart';
import 'package:futuremug_interviewer/shared/widgets/app_surfaces.dart';
import 'package:futuremug_interviewer/shared/widgets/error_view.dart';
import 'package:futuremug_interviewer/shared/widgets/search_field.dart';
import 'package:futuremug_interviewer/shared/widgets/state_views.dart';
import 'package:go_router/go_router.dart';

/// Open interview requests offered to this panel, with client-side search,
/// filter and sort (the API has none).
class RequestListScreen extends ConsumerWidget {
  const RequestListScreen({super.key});

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(requestsControllerProvider.notifier).refresh();
    } on Object catch (e) {
      if (context.mounted) AppSnackbar.showError(context, AppSnackbar.messageOf(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(requestQueryProvider);
    final requests = ref.watch(filteredRequestsProvider);
    final total = ref.watch(requestsControllerProvider).valueOrNull?.length ?? 0;
    void update(RequestQuery q) => ref.read(requestQueryProvider.notifier).state = q;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        title: PageTitle(
          title: 'Requests',
          subtitle: total == 0
              ? 'Interview opportunities for you'
              : '$total open · first to accept wins',
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton.filledTonal(
              tooltip: 'Sort',
              icon: const Icon(Icons.swap_vert_rounded),
              onPressed: () => _showSort(context, ref),
            ),
          ),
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
              child: AppSearchField(
                hint: 'Search job, candidate or ID',
                initialValue: query.search,
                onChanged: (v) => update(query.copyWith(search: v)),
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                children: [
                  FilterChip(
                    label: const Text('All'),
                    selected: !query.hasFilters,
                    onSelected: (_) => update(
                      query.copyWith(type: () => null, tier: () => null),
                    ),
                  ),
                  for (final type in RequestType.values) ...[
                    const SizedBox(width: AppSpacing.sm),
                    FilterChip(
                      label: Text(type.label),
                      selected: query.type == type,
                      onSelected: (on) =>
                          update(query.copyWith(type: () => on ? type : null)),
                    ),
                  ],
                  for (final tier in PanelTier.values) ...[
                    const SizedBox(width: AppSpacing.sm),
                    FilterChip(
                      label: Text(tier.label),
                      selected: query.tier == tier,
                      onSelected: (on) =>
                          update(query.copyWith(tier: () => on ? tier : null)),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: requests.when(
                loading: () => const SkeletonList(height: 190),
                error: (e, _) => ErrorView(
                  error: e,
                  onRetry: () => ref.invalidate(requestsControllerProvider),
                ),
                data: (items) {
                  if (items.isEmpty) {
                    final filtered = total > 0;
                    return RefreshIndicator(
                      onRefresh: () => _refresh(context, ref),
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          const SizedBox(height: 60),
                          EmptyState(
                            icon: filtered
                                ? Icons.search_off_rounded
                                : Icons.assignment_outlined,
                            title: filtered
                                ? 'No matching requests'
                                : 'No interview requests right now',
                            message: filtered
                                ? 'Try different keywords or filters.'
                                : 'New requests will appear here and you will get a notification.',
                            actionLabel: !filtered
                                ? 'Refresh'
                                : (query.hasFilters ? 'Clear filters' : null),
                            onAction: !filtered
                                ? () => _refresh(context, ref)
                                : () => update(
                                      query.copyWith(
                                        type: () => null,
                                        tier: () => null,
                                      ),
                                    ),
                          ),
                        ],
                      ),
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: () => _refresh(context, ref),
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      itemCount: items.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.md),
                      itemBuilder: (context, i) => RequestCard(
                        request: items[i],
                        onTap: () => context.go(
                          AppRoutes.requestDetail(items[i].requestId),
                        ),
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

  void _showSort(BuildContext context, WidgetRef ref) {
    final current = ref.read(requestQueryProvider);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                child: Text(
                  'Sort requests',
                  style: Theme.of(sheet).textTheme.titleLarge,
                ),
              ),
              for (final sort in RequestSort.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    color: current.sort == sort
                        ? AppColors.primarySoft
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    child: ListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      leading: Icon(
                        _sortIcon(sort),
                        color: current.sort == sort
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                      title: Text(
                        sort.label,
                        style: Theme.of(sheet).textTheme.titleSmall?.copyWith(
                              color: current.sort == sort
                                  ? AppColors.primary
                                  : AppColors.textPrimary,
                            ),
                      ),
                      trailing: current.sort == sort
                          ? const Icon(
                              Icons.check_circle_rounded,
                              color: AppColors.primary,
                            )
                          : null,
                      onTap: () {
                        ref.read(requestQueryProvider.notifier).state =
                            current.copyWith(sort: sort);
                        Navigator.of(sheet).pop();
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static IconData _sortIcon(RequestSort sort) => switch (sort) {
        RequestSort.newest => Icons.schedule_rounded,
        RequestSort.oldest => Icons.history_rounded,
        RequestSort.earliestSlot => Icons.event_rounded,
        RequestSort.highestAmount => Icons.trending_up_rounded,
        RequestSort.lowestAmount => Icons.trending_down_rounded,
      };
}
