import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_error.dart';
import '../../../core/widgets/status_view.dart';
import '../application/pricing_providers.dart';
import '../domain/price_list.dart';
import 'widgets/price_list_labels.dart';

/// Yonetim: fiyat listeleri (varsayilan once). Yalnizca admin.
class PriceListListScreen extends ConsumerWidget {
  const PriceListListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lists = ref.watch(priceListsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Fiyat listeleri')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/admin/price-lists/new'),
        icon: const Icon(Icons.add),
        label: const Text('Yeni liste'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: lists.when(
            skipLoadingOnReload: true,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => StatusView(
              icon: Icons.cloud_off_rounded,
              title: 'Fiyat listeleri yüklenemedi',
              message: apiErrorMessage(error),
              actionLabel: 'Tekrar dene',
              onAction: () => ref.invalidate(priceListsProvider),
            ),
            data: (data) => data.isEmpty
                ? const StatusView(
                    icon: Icons.sell_outlined,
                    title: 'Henüz fiyat listesi yok',
                  )
                : RefreshIndicator(
                    onRefresh: () => ref.refresh(priceListsProvider.future),
                    child: ListView.separated(
                      // FAB son satiri ortmesin.
                      padding: const EdgeInsets.only(top: 8, bottom: 88),
                      itemCount: data.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) =>
                          _PriceListTile(list: data[index]),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _PriceListTile extends StatelessWidget {
  const _PriceListTile({required this.list});

  final PriceList list;

  @override
  Widget build(BuildContext context) {
    final details = [
      '${list.itemCount} ürün',
      '${list.customerCount} müşteri',
      describeValidity(list),
    ];
    return ListTile(
      key: ValueKey(list.id),
      leading: const CircleAvatar(child: Icon(Icons.sell_outlined)),
      title: Text(list.name),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(details.join(' · ')),
          if (list.isDefault || !list.isCurrentlyValid)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: PriceListBadges(list: list),
            ),
        ],
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.go('/admin/price-lists/${list.id}'),
    );
  }
}
