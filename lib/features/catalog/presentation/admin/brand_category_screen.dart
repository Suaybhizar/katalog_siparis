import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/status_view.dart';
import '../../application/catalog_providers.dart';
import '../../domain/catalog_filters.dart';
import 'catalog_entry_dialog.dart';

/// Marka ve kategori yonetimi. Telefonda iki sekme, genis ekranda yan yana.
/// Yalnizca admin.
class BrandCategoryScreen extends StatelessWidget {
  const BrandCategoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const title = Text('Marka ve kategoriler');
        if (constraints.maxWidth >= 720) {
          return Scaffold(
            appBar: AppBar(title: title),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _BrandPanel()),
                    VerticalDivider(width: 1),
                    Expanded(child: _CategoryPanel()),
                  ],
                ),
              ),
            ),
          );
        }
        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: title,
              bottom: const TabBar(
                tabs: [Tab(text: 'Markalar'), Tab(text: 'Kategoriler')],
              ),
            ),
            body: const TabBarView(children: [_BrandPanel(), _CategoryPanel()]),
          ),
        );
      },
    );
  }
}

class _BrandPanel extends ConsumerWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Panel<Brand>(
      state: ref.watch(brandsProvider),
      countLabel: 'marka',
      addLabel: 'Yeni marka',
      emptyIcon: Icons.label_outline,
      onAdd: () => showBrandDialog(context),
      onRetry: () => ref.invalidate(brandsProvider),
      itemBuilder: (brand, _) => ListTile(
        key: ValueKey(brand.id),
        title: Text(brand.name),
        trailing: const Icon(Icons.edit_outlined, size: 20),
        onTap: () => showBrandDialog(context, existing: brand),
      ),
    );
  }
}

class _CategoryPanel extends ConsumerWidget {
  const _CategoryPanel();

  /// Girinti; bozuk veride (dongu) sonsuza gitmez.
  static int _depth(Category category, List<Category> all) {
    final byId = {for (final c in all) c.id: c};
    final seen = {category.id};
    var depth = 0;
    var parent = byId[category.parentId];
    while (parent != null && seen.add(parent.id)) {
      depth++;
      parent = byId[parent.parentId];
    }
    return depth;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Panel<Category>(
      state: ref.watch(categoriesProvider),
      countLabel: 'kategori',
      addLabel: 'Yeni kategori',
      emptyIcon: Icons.category_outlined,
      onAdd: () => showCategoryDialog(context),
      onRetry: () => ref.invalidate(categoriesProvider),
      itemBuilder: (category, all) {
        final depth = _depth(category, all);
        return ListTile(
          key: ValueKey(category.id),
          // Dar ekranda derin girinti metne yer birakmali.
          contentPadding:
              EdgeInsets.only(left: 16 + 24.0 * depth.clamp(0, 4), right: 16),
          leading: depth == 0
              ? null
              : const Icon(Icons.subdirectory_arrow_right, size: 20),
          title: Text(category.name),
          subtitle: Text('Sıra: ${category.sortOrder}'),
          trailing: const Icon(Icons.edit_outlined, size: 20),
          onTap: () => showCategoryDialog(context, existing: category),
        );
      },
    );
  }
}

class _Panel<T> extends StatelessWidget {
  const _Panel({
    required this.state,
    required this.countLabel,
    required this.addLabel,
    required this.emptyIcon,
    required this.onAdd,
    required this.onRetry,
    required this.itemBuilder,
  });

  final AsyncValue<List<T>> state;
  final String countLabel;
  final String addLabel;
  final IconData emptyIcon;
  final VoidCallback onAdd;
  final VoidCallback onRetry;
  final Widget Function(T item, List<T> all) itemBuilder;

  @override
  Widget build(BuildContext context) {
    return state.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => StatusView(
        icon: Icons.cloud_off_rounded,
        title: 'Liste yüklenemedi',
        message: apiErrorMessage(error),
        actionLabel: 'Tekrar dene',
        onAction: onRetry,
      ),
      data: (items) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            // Buyuk yazida dugme alt satira iner.
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Text(
                  '${items.length} $countLabel',
                  style: const TextStyle(color: AppColors.inkMuted),
                ),
                FilledButton.icon(
                  onPressed: onAdd,
                  icon: const Icon(Icons.add),
                  label: Text(addLabel),
                ),
              ],
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? StatusView(
                    icon: emptyIcon,
                    title: 'Henüz $countLabel yok',
                    message: '"$addLabel" ile başlayın.',
                  )
                : ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, index) => itemBuilder(items[index], items),
                  ),
          ),
        ],
      ),
    );
  }
}
