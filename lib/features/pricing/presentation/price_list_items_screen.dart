import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/price_format.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/status_view.dart';
import '../application/pricing_providers.dart';
import '../domain/price_list.dart';
import 'widgets/price_input_dialog.dart';
import 'widgets/price_list_labels.dart';
import 'widgets/product_picker_dialog.dart';

/// Bir fiyat listesinin urun fiyatlari: arama, sonsuz kaydirma, fiyat
/// ekleme/duzenleme/kaldirma. Liste ayarlari ayri formda. Yalnizca admin.
class PriceListItemsScreen extends ConsumerWidget {
  const PriceListItemsScreen({super.key, required this.priceListId});

  /// Son satira bu kadar kala sonraki sayfa istenir.
  static const prefetchDistance = 5;

  final int priceListId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(priceListProvider(priceListId));
    final title = list.valueOrNull?.name ?? 'Fiyat listesi';

    if (list.hasError && !list.hasValue) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: StatusView(
          icon: Icons.error_outline_rounded,
          title: 'Fiyat listesi açılamadı',
          message: apiErrorMessage(list.error!),
          actionLabel: 'Tekrar dene',
          onAction: () => ref.invalidate(priceListProvider(priceListId)),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: 'Liste ayarları',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.go('/admin/price-lists/$priceListId/edit'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addItem(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Ürün fiyatı ekle'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            children: [
              if (list.valueOrNull case final l?) _ListSummary(list: l),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: _ItemSearchField(priceListId: priceListId),
              ),
              Expanded(child: _ItemList(priceListId: priceListId)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _addItem(BuildContext context, WidgetRef ref) async {
    final product = await showProductPicker(context);
    if (product == null || !context.mounted) return;
    final result = await showPriceDialog(
      context,
      productName: product.name,
      details: '${product.brandName} · ${product.barcode}\n'
          'Ürün listede varsa fiyatı güncellenir.',
      basePriceKurus: product.basePriceKurus,
    );
    if (result is! PriceSaved || !context.mounted) return;
    await _run(
      context,
      () => ref
          .read(pricingActionsProvider)
          .saveItem(priceListId, product.id, result.priceKurus),
      'Fiyat kaydedildi.',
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

class _ListSummary extends StatelessWidget {
  const _ListSummary({required this.list});

  final PriceList list;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '${list.itemCount} ürün · ${list.customerCount} müşteri · '
            '${describeValidity(list)}',
            style: const TextStyle(color: AppColors.inkMuted),
          ),
          PriceListBadges(list: list),
        ],
      ),
    );
  }
}

class _ItemSearchField extends ConsumerStatefulWidget {
  const _ItemSearchField({required this.priceListId});

  static const debounce = Duration(milliseconds: 300);

  final int priceListId;

  @override
  ConsumerState<_ItemSearchField> createState() => _ItemSearchFieldState();
}

class _ItemSearchFieldState extends ConsumerState<_ItemSearchField> {
  late final _controller = TextEditingController(
      text: ref.read(priceListItemSearchProvider(widget.priceListId)));
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    setState(() {}); // temizle dugmesi
    _debounce?.cancel();
    _debounce = Timer(_ItemSearchField.debounce, () => _apply(value));
  }

  void _apply(String value) {
    _debounce?.cancel();
    if (!mounted) return;
    ref.read(priceListItemSearchProvider(widget.priceListId).notifier).state =
        value;
  }

  void _clear() {
    _controller.clear();
    setState(() {});
    _apply('');
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      onChanged: _onChanged,
      onSubmitted: _apply,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        border: const OutlineInputBorder(),
        isDense: true,
        prefixIcon: const Icon(Icons.search),
        hintText: 'Listede ürün, marka veya barkod ara',
        suffixIcon: _controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Aramayı temizle',
                icon: const Icon(Icons.close),
                onPressed: _clear,
              ),
      ),
    );
  }
}

class _ItemList extends ConsumerWidget {
  const _ItemList({required this.priceListId});

  final int priceListId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = priceListItemsProvider(priceListId);
    final state = ref.watch(provider);
    return state.when(
      skipLoadingOnReload: true,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => StatusView(
        icon: Icons.cloud_off_rounded,
        title: 'Fiyatlar yüklenemedi',
        message: apiErrorMessage(error),
        actionLabel: 'Tekrar dene',
        onAction: () => ref.invalidate(provider),
      ),
      data: (data) {
        if (data.items.isEmpty) {
          final searching = ref
              .watch(priceListItemSearchProvider(priceListId))
              .trim()
              .isNotEmpty;
          return StatusView(
            icon: Icons.sell_outlined,
            title: searching ? 'Ürün bulunamadı' : 'Listede henüz fiyat yok',
            message: searching
                ? 'Farklı bir kelime deneyin.'
                : '"Ürün fiyatı ekle" ile başlayın.',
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
                    return _LoadMoreFooter(
                      state: data,
                      onRetry: notifier.loadMore,
                    );
                  }
                  if (data.hasMore &&
                      index >=
                          data.items.length -
                              PriceListItemsScreen.prefetchDistance) {
                    // Build sirasinda durum degistirilmez.
                    Future.microtask(notifier.loadMore);
                  }
                  return _ItemTile(
                    priceListId: priceListId,
                    item: data.items[index],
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

class _ItemTile extends ConsumerWidget {
  const _ItemTile({required this.priceListId, required this.item});

  final int priceListId;
  final PriceListItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      key: ValueKey(item.productId),
      title: Text(item.productName),
      subtitle: Text('${item.brandName} · ${item.barcode}\n'
          'Temel fiyat: ${formatKurusExVat(item.basePriceKurus)}'),
      isThreeLine: true,
      trailing: Text(
        formatKurusExVat(item.priceKurus),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      onTap: () => _edit(context, ref),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final result = await showPriceDialog(
      context,
      productName: item.productName,
      details: '${item.brandName} · ${item.barcode}',
      basePriceKurus: item.basePriceKurus,
      currentKurus: item.priceKurus,
      removeLabel: 'Listeden çıkar',
    );
    if (!context.mounted) return;
    final actions = ref.read(pricingActionsProvider);
    switch (result) {
      case PriceSaved(:final priceKurus):
        await _run(
          context,
          () => actions.saveItem(priceListId, item.productId, priceKurus),
          'Fiyat kaydedildi.',
        );
      case PriceRemoved():
        await _run(
          context,
          () => actions.deleteItem(priceListId, item.productId),
          '${item.productName} listeden çıkarıldı.',
        );
      case null:
        break;
    }
  }
}

class _LoadMoreFooter extends StatelessWidget {
  const _LoadMoreFooter({required this.state, required this.onRetry});

  final PriceListItemsState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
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
              'Diğer fiyatlar yüklenemedi. '
              '${apiErrorMessage(state.loadMoreError!)}',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Tekrar dene'),
              onPressed: onRetry,
            ),
          ],
        ),
      );
    }
    return const SizedBox(height: 16);
  }
}
