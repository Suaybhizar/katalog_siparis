import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/excel/excel_download_button.dart';
import '../../../../core/excel/excel_transfer.dart';
import '../../../../core/formatting/price_format.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/paging/paged_list_parts.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/product_image.dart';
import '../../../../core/widgets/status_view.dart';
import '../../application/product_admin_providers.dart';
import '../../domain/admin_product.dart';
import 'product_filter_fields.dart';

/// Yonetim: tum urunler (pasifler dahil). Yalnizca admin.
class ProductAdminListScreen extends ConsumerWidget {
  const ProductAdminListScreen({super.key});

  /// Son satira bu kadar kala sonraki sayfa istenir.
  static const prefetchDistance = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ürünler'),
        actions: [
          // Filtreden bagimsiz hepsi; duzeltilip Excel aktarimiyla yuklenir.
          ExcelDownloadButton.icon(
            label: 'Tüm ürünleri Excel indir',
            fileName: 'urunler.xlsx',
            download: () => ref.read(excelExporterProvider)('products.xlsx'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/admin/products/new'),
        icon: const Icon(Icons.add),
        label: const Text('Yeni ürün'),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 720;
          final search = PagedSearchField(
            provider: adminProductSearchProvider,
            hint: 'Ürün, marka veya barkod ara',
          );
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, wide ? 20 : 12, 16, 8),
                    child: wide
                        ? Column(
                            children: [
                              search,
                              const SizedBox(height: 12),
                              const ProductFilterFields(axis: Axis.horizontal),
                            ],
                          )
                        // Telefonda filtreler alt sayfada: listeye yer kalsin.
                        : Row(
                            children: [
                              Expanded(child: search),
                              const SizedBox(width: 8),
                              const ProductFilterButton(),
                            ],
                          ),
                  ),
                  const Expanded(child: _ProductList()),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ProductList extends ConsumerWidget {
  const _ProductList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(adminProductsProvider);
    return state.when(
      skipLoadingOnReload: true,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => StatusView(
        icon: Icons.cloud_off_rounded,
        title: 'Ürünler yüklenemedi',
        message: apiErrorMessage(error),
        actionLabel: 'Tekrar dene',
        onAction: () => ref.invalidate(adminProductsProvider),
      ),
      data: (data) {
        if (data.items.isEmpty) {
          final filtered =
              ref.watch(adminProductSearchProvider).trim().isNotEmpty ||
                  ref.watch(adminProductFilterProvider).count > 0;
          return StatusView(
            icon: Icons.inventory_2_outlined,
            title: filtered ? 'Ürün bulunamadı' : 'Henüz ürün yok',
            message: filtered
                ? 'Aramayı veya filtreleri değiştirin.'
                : '"Yeni ürün" ile başlayın.',
          );
        }
        final notifier = ref.read(adminProductsProvider.notifier);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (state.isLoading) const LinearProgressIndicator(minHeight: 2),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Text(
                '${data.totalCount} ürün',
                style: const TextStyle(color: AppColors.inkMuted),
              ),
            ),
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
                      errorLabel: 'Diğer ürünler yüklenemedi.',
                      onRetry: notifier.loadMore,
                    );
                  }
                  // Hata varsa kendiliginden denenmez; altta "Tekrar dene".
                  if (data.hasMore &&
                      data.loadMoreError == null &&
                      index >=
                          data.items.length -
                              ProductAdminListScreen.prefetchDistance) {
                    // Build sirasinda durum degistirilmez.
                    Future.microtask(notifier.loadMore);
                  }
                  return _ProductTile(product: data.items[index]);
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ProductTile extends StatelessWidget {
  const _ProductTile({required this.product});

  final AdminProduct product;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      key: ValueKey(product.id),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox.square(
          dimension: 48,
          child: ProductImage(
            imageUrl: product.thumbnailUrl ?? product.imageUrl,
            iconSize: 20,
          ),
        ),
      ),
      title: Text(product.name),
      subtitle: Text('${product.brand} · ${product.category}\n'
          '${product.barcode} · ${formatKurusExVat(product.basePriceKurus)}'),
      isThreeLine: true,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!product.isActive)
            const Chip(
              label: Text('Pasif'),
              visualDensity: VisualDensity.compact,
              backgroundColor: AppColors.sunken,
            ),
          const Icon(Icons.chevron_right),
        ],
      ),
      onTap: () => context.go('/admin/products/${product.id}'),
    );
  }
}
