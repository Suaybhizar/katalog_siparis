import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'paged_result.dart';

/// Yuklenmis sayfalar.
class PagedState<T> {
  const PagedState({
    required this.items,
    required this.page,
    required this.totalCount,
    required this.hasMore,
    this.loadingMore = false,
    this.loadMoreError,
  });

  factory PagedState.first(PagedResult<T> page) => PagedState(
        items: page.items,
        page: page.page,
        totalCount: page.totalCount,
        hasMore: page.hasMore,
      );

  final List<T> items;
  final int page;
  final int totalCount;
  final bool hasMore;
  final bool loadingMore;

  /// Sonraki sayfa yuklenemediyse; liste yerinde kalir, altta "Tekrar dene".
  final Object? loadMoreError;

  PagedState<T> copyWith({bool? loadingMore, Object? loadMoreError}) =>
      PagedState(
        items: items,
        page: page,
        totalCount: totalCount,
        hasMore: hasMore,
        loadingMore: loadingMore ?? this.loadingMore,
        loadMoreError: loadMoreError,
      );

  /// Sonraki sayfayi ekler; arada veri degistiyse tekrar eden oge atlanir.
  PagedState<T> append(PagedResult<T> next, Object Function(T) keyOf) {
    final seen = {for (final i in items) keyOf(i)};
    return PagedState(
      items: [...items, ...next.items.where((i) => seen.add(keyOf(i)))],
      page: next.page,
      totalCount: next.totalCount,
      hasMore: next.hasMore,
    );
  }
}

/// Sayfali liste (sonsuz kaydirma). [watchInputs]'taki arama degisince ilk
/// sayfa yeniden yuklenir; eski isteklerin yaniti atilir.
abstract class PagedController<T, A>
    extends AutoDisposeFamilyAsyncNotifier<PagedState<T>, A> {
  int _generation = 0;

  Future<PagedResult<T>> load(int page);

  /// Degisince listeyi bastan yukleyen girdiler (repository, arama).
  void watchInputs();

  Object keyOf(T item);

  @override
  Future<PagedState<T>> build(A arg) async {
    _generation++;
    watchInputs();
    return PagedState.first(await load(1));
  }

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null ||
        state.isLoading ||
        !current.hasMore ||
        current.loadingMore) {
      return;
    }

    final generation = _generation;
    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final next = await load(current.page + 1);
      if (generation != _generation) return;
      state = AsyncData(current.append(next, keyOf));
    } catch (error) {
      if (generation != _generation) return;
      state = AsyncData(current.copyWith(loadMoreError: error));
    }
  }
}
