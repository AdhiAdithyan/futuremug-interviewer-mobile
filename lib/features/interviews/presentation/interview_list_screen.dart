import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/router/app_routes.dart';
import 'package:futuremug_interviewer/core/theme/app_colors.dart';
import 'package:futuremug_interviewer/core/utils/search_helper.dart';
import 'package:futuremug_interviewer/features/interviews/application/interviews_controller.dart';
import 'package:futuremug_interviewer/features/interviews/domain/interview.dart';
import 'package:futuremug_interviewer/features/interviews/presentation/interview_widgets.dart';
import 'package:futuremug_interviewer/shared/widgets/app_snackbar.dart';
import 'package:futuremug_interviewer/shared/widgets/app_surfaces.dart';
import 'package:futuremug_interviewer/shared/widgets/error_view.dart';
import 'package:futuremug_interviewer/shared/widgets/search_field.dart';
import 'package:futuremug_interviewer/shared/widgets/state_views.dart';
import 'package:go_router/go_router.dart';

/// My interviews: Upcoming · Today · Completed (API v1 §05), 20 per page.
class InterviewListScreen extends ConsumerWidget {
  const InterviewListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topInset = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: DefaultTabController(
        length: InterviewFilter.values.length,
        child: Scaffold(
          body: Column(
            children: [
              GradientHeader(
                padding: EdgeInsets.fromLTRB(20, topInset + 12, 20, 20),
                child: MaxWidth(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (Navigator.of(context).canPop()) ...[
                            IconButton(
                              onPressed: () => Navigator.of(context).maybePop(),
                              icon: const Icon(Icons.arrow_back_rounded),
                              color: Colors.white,
                              tooltip: 'Back',
                            ),
                            const SizedBox(width: 4),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'My interviews',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Your schedule, confirmations and history',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: Colors.white70),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.18),
                              ),
                            ),
                            child: const Icon(
                              Icons.event_note_rounded,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppSearchField(
                        hint: 'Search job, candidate or ID',
                        initialValue: ref.read(interviewSearchProvider),
                        onChanged: (v) =>
                            ref.read(interviewSearchProvider.notifier).state = v,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(40),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                        child: TabBar(
                          splashBorderRadius: BorderRadius.circular(40),
                          indicatorSize: TabBarIndicatorSize.tab,
                          dividerColor: Colors.transparent,
                          labelPadding:
                              const EdgeInsets.symmetric(horizontal: 4),
                          indicator: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(40),
                          ),
                          labelColor: AppColors.navy,
                          unselectedLabelColor: Colors.white70,
                          labelStyle: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                          unselectedLabelStyle: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                          tabs: [
                            for (final f in InterviewFilter.values)
                              Tab(height: 36, text: f.label),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: MaxWidth(
                  child: TabBarView(
                    children: [
                      for (final f in InterviewFilter.values)
                        _InterviewTab(filter: f),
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

class _InterviewTab extends ConsumerWidget {
  const _InterviewTab({required this.filter});

  final InterviewFilter filter;

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(interviewsControllerProvider(filter).notifier).refresh();
    } on Object catch (e) {
      if (context.mounted) {
        AppSnackbar.showError(context, AppSnackbar.messageOf(e));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(interviewsControllerProvider(filter));
    final search = ref.watch(interviewSearchProvider);

    return async.when(
      loading: () => const SkeletonList(),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () => ref.invalidate(interviewsControllerProvider(filter)),
      ),
      data: (state) {
        final items = state.items
            .where(
              (i) => SearchHelper.matches(search, [
                i.jobTitle,
                i.candidateName,
                '${i.interviewId}',
                '#${i.interviewId}',
                i.statusLabel,
              ]),
            )
            .toList();

        if (items.isEmpty) {
          return RefreshIndicator(
            onRefresh: () => _refresh(context, ref),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 60),
                EmptyState(
                  icon: search.isNotEmpty
                      ? Icons.search_off_rounded
                      : Icons.event_available_outlined,
                  title: search.isNotEmpty
                      ? 'No interviews match your search'
                      : switch (filter) {
                          InterviewFilter.upcoming => 'No upcoming interviews',
                          InterviewFilter.today => 'No interviews today',
                          InterviewFilter.completed =>
                            'No completed interviews yet',
                        },
                  message: search.isNotEmpty
                      ? 'Try another keyword.'
                      : filter == InterviewFilter.completed
                          ? null
                          : 'Accept a request to book an interview.',
                ),
              ],
            ),
          );
        }

        return NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.extentAfter < 300 && state.hasMore) {
              unawaited(
                ref
                    .read(interviewsControllerProvider(filter).notifier)
                    .loadMore()
                    .catchError((Object _) {}),
              );
            }
            return false;
          },
          child: RefreshIndicator(
            onRefresh: () => _refresh(context, ref),
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.lg),
              itemCount: items.length + (state.hasMore ? 1 : 0),
              separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
              itemBuilder: (context, i) {
                if (i >= items.length) {
                  return const Padding(
                    padding: EdgeInsets.all(AppSpacing.lg),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    ),
                  );
                }
                final interview = items[i];
                return InterviewCard(
                  interview: interview,
                  onTap: () => context.go(
                    AppRoutes.interviewDetail(interview.interviewId),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
