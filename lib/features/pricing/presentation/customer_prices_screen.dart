import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatting/price_format.dart';
import '../../../core/network/api_error.dart';
import '../../../core/paging/paged_list_parts.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/status_view.dart';
import '../../customers/application/customer_admin_providers.dart';
import '../application/pricing_providers.dart';
import '../domain/customer_price.dart';
import 'widgets/price_input_dialog.dart';
import 'widgets/product_picker_dialog.dart';

/// Musteriye ozel fiyatlar (fiyat onceliginde en ustte, D-032). Her satir
/// ozel fiyat olmasaydi gecerli olacak fiyati ve kaynagini da gosterir.
/// Yalnizca admin; bayi kendi fiyatini katalogda gorur.
class CustomerPricesScreen extends ConsumerWidget {
  const CustomerPricesScreen({super.key, required this.customerId});

  /// Son satira bu kadar kala sonraki sayfa istenir.
  static const prefetchDistance = 5;

  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Musteri formu altta acik oldugundan ayrinti genelde bellekte.
    final customer = ref.watch(customerDetailProvider(customerId)).valueOrNull;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Özel fiyatlar'),
            if (customer != null)
              Text(
                customer.name,
                style: Theme.of(context).textTheme.bodySmall,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Özel fiyat ekle'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Text(
                  'Özel fiyat, müşterinin fiyat listesinden ve varsayılan '
                  'listeden önce gelir. Silinirse ürün liste fiyatına döner.',
                  style: TextStyle(color: AppColors.inkMuted),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: PagedSearchField(
                  provider: customerPriceSearchProvider(customerId),
                  hint: 'Ürün, marka veya barkod ara',
                ),
              ),
              Expanded(child: _PriceList(customerId: customerId)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final product = await showProductPicker(context);
    if (product == null || !context.mounted) return;
    final result = await showPriceDialog(
      context,
      productName: product.name,
      details: '${product.brandName} · ${product.barcode}\n'
          'Üründe özel fiyat varsa güncellenir.',
      basePriceKurus: product.basePriceKurus,
    );
    if (result is! PriceSaved || !context.mounted) return;
    await _run(
      context,
      () => ref
          .read(pricingActionsProvider)
          .saveCustomerPrice(customerId, product.id, result.priceKurus),
      'Özel fiyat kaydedildi.',
    );
  }
}

/// Islemi calistirir, sonucu bildirim olarak gosterir.
Future<void> _run(
  BuildContext context,
  Future<void> Function() action,
  String success,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    messenger.showSnackBar(SnackBar(content: Text(success)));
  } catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(apiErrorMessage(error))));
  }
}

class _PriceList extends ConsumerWidget {
  const _PriceList({required this.customerId});

  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = customerPricesProvider(customerId);
    final state = ref.watch(provider);
    return state.when(
      skipLoadingOnReload: true,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => StatusView(
        icon: Icons.cloud_off_rounded,
        title: 'Özel fiyatlar yüklenemedi',
        message: apiErrorMessage(error),
        actionLabel: 'Tekrar dene',
        onAction: () => ref.invalidate(provider),
      ),
      data: (data) {
        if (data.items.isEmpty) {
          final searching = ref
              .watch(customerPriceSearchProvider(customerId))
              .trim()
              .isNotEmpty;
          return StatusView(
            icon: Icons.sell_outlined,
            title: searching ? 'Ürün bulunamadı' : 'Özel fiyat yok',
            message: searching
                ? 'Farklı bir kelime deneyin.'
                : 'Müşteri, fiyat listesindeki fiyatları görür.',
          );
        }
        final notifier = ref.read(provider.notifier);
        return Column(
          children: [
            if (state.isLoading) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: ListView.separated(
                // FAB son satiri ortmesin.
                padding: const EdgeInsets.only(bottom: 88),
                itemCount: data.items.length + 1,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  if (index == data.items.length) {
                    return LoadMoreFooter(
                      state: data,
                      errorLabel: 'Diğer fiyatlar yüklenemedi.',
                      onRetry: notifier.loadMore,
                    );
                  }
                  // Hata varsa kendiliginden denenmez; altta "Tekrar dene".
                  if (data.hasMore &&
                      data.loadMoreError == null &&
                      index >=
                          data.items.length -
                              CustomerPricesScreen.prefetchDistance) {
                    // Build sirasinda durum degistirilmez.
                    Future.microtask(notifier.loadMore);
                  }
                  return _PriceTile(
                    customerId: customerId,
                    price: data.items[index],
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PriceTile extends ConsumerWidget {
  const _PriceTile({required this.customerId, required this.price});

  final String customerId;
  final CustomerPrice price;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      key: ValueKey(price.productId),
      title: Text(price.productName),
      subtitle: Text('${price.brandName} · ${price.barcode}\n'
          'Özel fiyat olmasa: ${formatKurusExVat(price.fallbackKurus)} '
          '(${price.fallbackSource.label})'),
      isThreeLine: true,
      trailing: Text(
        formatKurusExVat(price.priceKurus),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      onTap: () => _edit(context, ref),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final result = await showPriceDialog(
      context,
      productName: price.productName,
      details: '${price.brandName} · ${price.barcode}\n'
          'Özel fiyat olmasa: ${formatKurusExVat(price.fallbackKurus)} '
          '(${price.fallbackSource.label})',
      currentKurus: price.priceKurus,
      removeLabel: 'Özel fiyatı sil',
    );
    if (!context.mounted) return;
    final actions = ref.read(pricingActionsProvider);
    switch (result) {
      case PriceSaved(:final priceKurus):
        await _run(
          context,
          () => actions.saveCustomerPrice(
              customerId, price.productId, priceKurus),
          'Özel fiyat kaydedildi.',
        );
      case PriceRemoved():
        await _run(
          context,
          () => actions.deleteCustomerPrice(customerId, price.productId),
          'Özel fiyat silindi; ürün liste fiyatına döndü.',
        );
      case null:
        break;
    }
  }
}
