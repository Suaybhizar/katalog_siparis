import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/widgets/status_view.dart';
import '../../application/customer_providers.dart';
import '../../domain/customer.dart';

/// Sayfali musteri listesi: yukleniyor, hata (tekrar dene), bos ve sonsuz
/// kaydirma. Satirin gorunumu [itemBuilder] ile verilir.
class CustomerListView extends ConsumerWidget {
  const CustomerListView({
    super.key,
    required this.scope,
    required this.itemBuilder,
  });

  /// Son satira bu kadar kala sonraki sayfa istenir.
  static const prefetchDistance = 5;

  final CustomerListScope scope;
  final Widget Function(BuildContext context, Customer customer) itemBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = customerListProvider(scope);
    final state = ref.watch(provider);

    return state.when(
      // Arama degisince eski liste kalir, ustte ince cubuk gorunur.
      skipLoadingOnReload: true,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => StatusView(
        icon: Icons.cloud_off_rounded,
        title: 'Müşteriler yüklenemedi',
        message: apiErrorMessage(error),
        actionLabel: 'Tekrar dene',
        onAction: () => ref.invalidate(provider),
      ),
      data: (data) {
        if (data.items.isEmpty) {
          final searching =
              ref.watch(customerSearchQueryProvider(scope)).trim().isNotEmpty;
          return StatusView(
            icon: Icons.person_search_rounded,
            title: 'Müşteri bulunamadı',
            message: searching ? 'Farklı bir kelime deneyin.' : null,
          );
        }
        final notifier = ref.read(provider.notifier);
        return Column(
          children: [
            if (state.isLoading) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: ListView.separated(
                itemCount: data.items.length + 1,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  if (index == data.items.length) {
                    return _LoadMoreFooter(scope: scope, state: data);
                  }
                  // Hata varsa kendiliginden denenmez; altta "Tekrar dene".
                  if (data.hasMore &&
                      data.loadMoreError == null &&
                      index >= data.items.length - prefetchDistance) {
                    // Build sirasinda durum degistirilmez; is bir sonraki
                    // adimda. loadMore ayni anda tek istek gonderir.
                    Future.microtask(notifier.loadMore);
                  }
                  return itemBuilder(context, data.items[index]);
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Liste sonu: sonraki sayfa yukleniyor, yuklenemedi (tekrar dene) veya bos.
class _LoadMoreFooter extends ConsumerWidget {
  const _LoadMoreFooter({required this.scope, required this.state});

  final CustomerListScope scope;
  final CustomerListState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (state.loadingMore) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(
          child: SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }
    if (state.loadMoreError != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              'Diğer müşteriler yüklenemedi. '
              '${apiErrorMessage(state.loadMoreError!)}',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Tekrar dene'),
              onPressed: () =>
                  ref.read(customerListProvider(scope).notifier).loadMore(),
            ),
          ],
        ),
      );
    }
    return const SizedBox(height: 16);
  }
}
