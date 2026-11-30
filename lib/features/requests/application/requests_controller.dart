import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/utils/search_helper.dart';
import 'package:futuremug_interviewer/features/requests/data/requests_repository.dart';
import 'package:futuremug_interviewer/features/requests/domain/interview_request.dart';

/// Open requests offered to this panel. Refreshed on open, resume,
/// pull-to-refresh and pushes (API v1 §03).
class RequestsController extends AsyncNotifier<List<InterviewRequest>> {
  @override
  Future<List<InterviewRequest>> build() =>
      ref.read(requestsRepositoryProvider).list();

  Future<void> refresh() async {
    final previous = state.valueOrNull;
    try {
      final fresh = await ref.read(requestsRepositoryProvider).list();
      state = AsyncData(fresh);
    } on Object catch (error, stackTrace) {
      // Keep showing the old list when a background refresh fails.
      state = previous == null
          ? AsyncError(error, stackTrace)
          : AsyncData(previous);
      if (previous == null) return;
      rethrow;
    }
  }

  /// Closed (taken / declined / expired): drop it from the list.
  void remove(int requestId) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      current.where((r) => r.requestId != requestId).toList(growable: false),
    );
  }
}

final requestsControllerProvider =
    AsyncNotifierProvider<RequestsController, List<InterviewRequest>>(
      RequestsController.new,
    );

final requestDetailProvider = FutureProvider.autoDispose
    .family<InterviewRequest, int>(
      (ref, id) => ref.watch(requestsRepositoryProvider).detail(id),
    );

// ------------------------------------------------------- search / filter

enum RequestSort {
  newest('Newest first'),
  oldest('Oldest first'),
  earliestSlot('Earliest interview'),
  highestAmount('Highest amount'),
  lowestAmount('Lowest amount');

  const RequestSort(this.label);
  final String label;
}

class RequestQuery {
  const RequestQuery({
    this.search = '',
    this.type,
    this.tier,
    this.sort = RequestSort.newest,
  });

  final String search;
  final RequestType? type;
  final PanelTier? tier;
  final RequestSort sort;

  bool get hasFilters => type != null || tier != null;

  RequestQuery copyWith({
    String? search,
    RequestType? Function()? type,
    PanelTier? Function()? tier,
    RequestSort? sort,
  }) => RequestQuery(
    search: search ?? this.search,
    type: type != null ? type() : this.type,
    tier: tier != null ? tier() : this.tier,
    sort: sort ?? this.sort,
  );

  List<InterviewRequest> apply(List<InterviewRequest> all) {
    final result = all.where((r) {
      if (type != null && r.requestType != type) return false;
      if (tier != null && r.tier != tier) return false;
      return SearchHelper.matches(search, [
        r.jobTitle,
        r.candidateName,
        r.experience,
        r.levelLabel,
        '#${r.requestId}',
        '${r.requestId}',
      ]);
    }).toList();

    int byDate(DateTime? a, DateTime? b) {
      if (a == null && b == null) return 0;
      if (a == null) return 1;
      if (b == null) return -1;
      return a.compareTo(b);
    }

    switch (sort) {
      case RequestSort.newest:
        result.sort((a, b) => byDate(b.receivedAt, a.receivedAt));
      case RequestSort.oldest:
        result.sort((a, b) => byDate(a.receivedAt, b.receivedAt));
      case RequestSort.earliestSlot:
        result.sort((a, b) => byDate(a.earliestSlot, b.earliestSlot));
      case RequestSort.highestAmount:
        result.sort(
          (a, b) => (b.panelAmount ?? 0).compareTo(a.panelAmount ?? 0),
        );
      case RequestSort.lowestAmount:
        result.sort(
          (a, b) => (a.panelAmount ?? 0).compareTo(b.panelAmount ?? 0),
        );
    }
    return result;
  }
}

final requestQueryProvider = StateProvider<RequestQuery>(
  (ref) => const RequestQuery(),
);

final filteredRequestsProvider = Provider<AsyncValue<List<InterviewRequest>>>((
  ref,
) {
  final query = ref.watch(requestQueryProvider);
  return ref.watch(requestsControllerProvider).whenData(query.apply);
});
