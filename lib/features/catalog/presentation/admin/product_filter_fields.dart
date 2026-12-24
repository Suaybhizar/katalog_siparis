import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/catalog_providers.dart';
import '../../application/product_admin_providers.dart';
import 'catalog_pickers.dart';

/// Marka, kategori ve durum filtreleri; secim hemen uygulanir.
class ProductFilterFields extends ConsumerWidget {
  const ProductFilterFields({super.key, required this.axis});

  final Axis axis;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(adminProductFilterProvider);
    void apply(AdminProductFilter value) =>
        ref.read(adminProductFilterProvider.notifier).state = value;

    final fields = [
      CatalogPicker(
        label: 'Marka',
        emptyLabel: 'Tüm markalar',
        options: ref.watch(brandsProvider).whenData(brandOptions),
        onRetry: () => ref.invalidate(brandsProvider),
        value: filter.brandId,
        onChanged: (v) => apply(AdminProductFilter(
          brandId: v,
          categoryId: filter.categoryId,
          isActive: filter.isActive,
        )),
      ),
      CatalogPicker(
        label: 'Kategori',
        emptyLabel: 'Tüm kategoriler',
        options: ref.watch(categoriesProvider).whenData(categoryOptions),
        onRetry: () => ref.invalidate(categoriesProvider),
        value: filter.categoryId,
        onChanged: (v) => apply(AdminProductFilter(
          brandId: filter.brandId,
          categoryId: v,
          isActive: filter.isActive,
        )),
      ),
      DropdownButtonFormField<bool?>(
        initialValue: filter.isActive,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Durum',
          border: OutlineInputBorder(),
        ),
        items: const [
          DropdownMenuItem(value: null, child: Text('Hepsi')),
          DropdownMenuItem(value: true, child: Text('Aktif')),
          DropdownMenuItem(value: false, child: Text('Pasif')),
        ],
        onChanged: (v) => apply(AdminProductFilter(
          brandId: filter.brandId,
          categoryId: filter.categoryId,
          isActive: v,
        )),
      ),
    ];

    if (axis == Axis.vertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final f in fields)
            Padding(padding: const EdgeInsets.only(bottom: 16), child: f),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, f) in fields.indexed) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: f),
        ],
      ],
    );
  }
}

/// Telefonda filtreleri alt sayfada acar; etkin filtre sayisini gosterir.
class ProductFilterButton extends ConsumerWidget {
  const ProductFilterButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(adminProductFilterProvider).count;
    return IconButton(
      tooltip: 'Filtrele',
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text('$count'),
        child: const Icon(Icons.tune_rounded),
      ),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const ProductFilterFields(axis: Axis.vertical),
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Tamam'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
