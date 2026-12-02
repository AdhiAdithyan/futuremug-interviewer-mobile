import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/features/interviews/data/interviews_repository.dart';
import 'package:futuremug_interviewer/features/interviews/domain/interview.dart';

class InterviewListState {
  const InterviewListState({
    required this.items,
    required this.page,
    required this.hasMore,
    this.loadingMore = false,
  });

  final List<Interview> items;
  final int page;
  final bool hasMore;
  final bool loadingMore;

  InterviewListState copyWith({
    List<Interview>? items,
    int? page,
    bool? hasMore,
    bool? loadingMore,
  }) => InterviewListState(
    items: items ?? this.items,
    page: page ?? this.page,
    hasMore: hasMore ?? this.hasMore,
    loadingMore: loadingMore ?? this.loadingMore,
  );
}

/// One paged list per filter (upcoming / today / completed).
class InterviewsController
    extends FamilyAsyncNotifier<InterviewListState, InterviewFilter> {
  InterviewsRepository get _repo => ref.read(interviewsRepositoryProvider);

  @override
  Future<InterviewListState> build(InterviewFilter arg) async {
    final page = await _repo.list(filter: arg);
    return InterviewListState(
      items: page.interviews,
      page: page.page,
      hasMore: page.hasMore,
    );
  }

  Future<void> refresh() async {
    final fresh = await _repo.list(filter: arg);
    state = AsyncData(
      InterviewListState(
        items: fresh.interviews,
        page: fresh.page,
        hasMore: fresh.hasMore,
      ),
    );
  }

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || !current.hasMore || current.loadingMore) return;
    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final next = await _repo.list(filter: arg, page: current.page + 1);
      // A late answer for another filter or page (or after a refresh
      // replaced the list) must not be appended.
      if (next.filter != arg ||
          next.page != current.page + 1 ||
          state.valueOrNull?.items != current.items) {
        final latest = state.valueOrNull;
        if (latest != null && latest.loadingMore) {
          state = AsyncData(latest.copyWith(loadingMore: false));
        }
        return;
      }
      state = AsyncData(
        current.copyWith(
          items: [...current.items, ...next.interviews],
          page: next.page,
          hasMore: next.hasMore,
          loadingMore: false,
        ),
      );
    } on Object {
      state = AsyncData(current.copyWith(loadingMore: false));
      rethrow;
    }
  }
}

final interviewsControllerProvider =
    AsyncNotifierProvider.family<
      InterviewsController,
      InterviewListState,
      InterviewFilter
    >(InterviewsController.new);

final interviewDetailProvider = FutureProvider.autoDispose
    .family<Interview, int>(
      (ref, id) => ref.watch(interviewsRepositoryProvider).detail(id),
    );

/// Search text on the interviews screen (client-side).
final interviewSearchProvider = StateProvider<String>((ref) => '');

/// Refreshes every interview list and open detail screens. Pass
/// `ref.invalidate` (works with both `Ref` and `WidgetRef`).
void refreshAllInterviews(void Function(ProviderOrFamily) invalidate) {
  for (final filter in InterviewFilter.values) {
    invalidate(interviewsControllerProvider(filter));
  }
  invalidate(interviewDetailProvider);
}
