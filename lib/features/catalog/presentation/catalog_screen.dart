import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/status_view.dart';
import '../application/catalog_providers.dart';
import '../application/catalog_view_providers.dart';
import '../domain/product.dart';
import 'widgets/catalog_search_field.dart';
import 'widgets/category_filter.dart';
import 'widgets/product_card.dart';

/// Katalog ana ekrani.
///
/// Yerlesim ekran genisligine gore degisir:
/// - < 1024 px (telefon, dikey tablet): kategori cipleri ust kisimda.
/// - >= 1024 px (yatay tablet, web): solda kategori kenar cubugu.
/// Izgara sutun sayisi kullanilabilir genislikten hesaplanir (2-5).
typedef ProductWidgetBuilder = Widget Function(Product product);

class CatalogScreen extends StatelessWidget {
  const CatalogScreen({
    super.key,
    this.actions = const [],
    this.cardActionBuilder,
    this.cardPriceBuilder,
  });

  /// Baslik satirinin sagindaki eylemler (ornek: musteri secimi, sepet).
  final List<Widget> actions;

  /// Her urun kartinin eylem ve fiyat yuvalari. Katalog siparis ozelligini
  /// bilmez; router bu yuvalari siparis bilesenleriyle doldurur.
  final ProductWidgetBuilder? cardActionBuilder;
  final ProductWidgetBuilder? cardPriceBuilder;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final expanded = constraints.maxWidth >= Breakpoints.expanded;
            final body = _CatalogBody(
              showPills: !expanded,
              horizontalPadding: constraints.maxWidth < Breakpoints.medium
                  ? AppSpace.lg
                  : AppSpace.xxl,
              actions: actions,
              cardActionBuilder: cardActionBuilder,
              cardPriceBuilder: cardPriceBuilder,
            );
            if (!expanded) return body;
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: Breakpoints.maxContentWidth,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(width: 264, child: CategorySidebar()),
                    const VerticalDivider(
                      width: 1,
                      thickness: 1,
                      color: AppColors.line,
                    ),
                    Expanded(child: body),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CatalogBody extends ConsumerWidget {
  const _CatalogBody({
    required this.showPills,
    required this.horizontalPadding,
    required this.actions,
    this.cardActionBuilder,
    this.cardPriceBuilder,
  });

  final bool showPills;
  final double horizontalPadding;
  final List<Widget> actions;
  final ProductWidgetBuilder? cardActionBuilder;
  final ProductWidgetBuilder? cardPriceBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(visibleProductsProvider);
    final hPad = EdgeInsets.symmetric(horizontal: horizontalPadding);

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: hPad.copyWith(top: AppSpace.xl),
          sliver: SliverToBoxAdapter(child: _Header(actions: actions)),
        ),
        if (showPills)
          SliverPadding(
            padding: const EdgeInsets.only(top: AppSpace.lg),
            sliver: SliverToBoxAdapter(child: CategoryPills(padding: hPad)),
          ),
        SliverPadding(
          padding: hPad.copyWith(top: AppSpace.lg, bottom: AppSpace.md),
          sliver: SliverToBoxAdapter(
            child: _ResultBar(count: products.valueOrNull?.length),
          ),
        ),
        ...products.when(
          loading: () => [_SkeletonGrid(padding: hPad)],
          error: (error, _) => [
            SliverFillRemaining(
              hasScrollBody: false,
              child: StatusView(
                icon: Icons.cloud_off_rounded,
                title: 'Ürünler yüklenemedi',
                message: 'Bağlantınızı kontrol edip tekrar deneyin.\n$error',
                actionLabel: 'Tekrar dene',
                onAction: () => ref.invalidate(productsProvider),
              ),
            ),
          ],
          data: (list) => list.isEmpty
              ? [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: StatusView(
                      icon: Icons.search_off_rounded,
                      title: 'Ürün bulunamadı',
                      message: 'Farklı bir kelime deneyin ya da kategori '
                          'filtresini kaldırın.',
                      actionLabel: 'Filtreleri temizle',
                      onAction: () {
                        ref.read(searchQueryProvider.notifier).state = '';
                        ref.read(selectedCategoryProvider.notifier).state =
                            null;
                      },
                    ),
                  ),
                ]
              : [
                  _ProductGrid(
                    products: list,
                    padding: hPad,
                    cardActionBuilder: cardActionBuilder,
                    cardPriceBuilder: cardPriceBuilder,
                  ),
                ],
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.actions});

  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TOPTAN KATALOG',
                    style:
                        textTheme.labelSmall?.copyWith(color: AppColors.clay),
                  ),
                  const SizedBox(height: AppSpace.xs),
                  Text('Katalog', style: textTheme.headlineMedium),
                ],
              ),
            ),
            ...actions,
          ],
        ),
        const SizedBox(height: AppSpace.lg),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: const CatalogSearchField(),
        ),
      ],
    );
  }
}

class _ResultBar extends ConsumerWidget {
  const _ResultBar({required this.count});

  final int? count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final sort = ref.watch(catalogSortProvider);
    final category = ref.watch(selectedCategoryProvider);

    return Row(
      children: [
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: count == null ? '' : '$count ürün',
                  style: textTheme.titleSmall,
                ),
                if (category != null)
                  TextSpan(
                    text: '  ·  $category',
                    style: textTheme.bodyMedium
                        ?.copyWith(color: AppColors.inkMuted),
                  ),
              ],
            ),
          ),
        ),
        PopupMenuButton<CatalogSort>(
          tooltip: 'Sırala',
          initialValue: sort,
          color: AppColors.surface,
          position: PopupMenuPosition.under,
          onSelected: (value) =>
              ref.read(catalogSortProvider.notifier).state = value,
          itemBuilder: (context) => [
            for (final option in CatalogSort.values)
              PopupMenuItem(value: option, child: Text(option.label)),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.sm,
              vertical: AppSpace.xs,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.swap_vert_rounded,
                  size: 18,
                  color: AppColors.inkMuted,
                ),
                const SizedBox(width: AppSpace.xs),
                Text(sort.label, style: textTheme.labelLarge),
                const Icon(Icons.expand_more_rounded, size: 18),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Sutun sayisi ve kart yuksekligi genislikten hesaplanir.
///
/// Sabit en-boy orani yerine `mainAxisExtent` kullaniliyor: gorsel kare
/// kalir, metin alani ise sistem yazi boyutuna (erisilebilirlik) gore
/// buyur ve tasma olmaz.
class _GridMetrics {
  _GridMetrics(double width, TextScaler scaler)
      : columns = (width / 230).floor().clamp(2, 5) {
    final tileWidth = (width - spacing * (columns - 1)) / columns;
    extent = tileWidth + scaler.scale(116) + 8;
  }

  static const double spacing = AppSpace.lg;
  final int columns;
  late final double extent;
}

class _ProductGrid extends StatelessWidget {
  const _ProductGrid({
    required this.products,
    required this.padding,
    this.cardActionBuilder,
    this.cardPriceBuilder,
  });

  final List<Product> products;
  final EdgeInsets padding;
  final ProductWidgetBuilder? cardActionBuilder;
  final ProductWidgetBuilder? cardPriceBuilder;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return SliverPadding(
      padding: padding.copyWith(bottom: AppSpace.xxxl),
      sliver: SliverLayoutBuilder(
        builder: (context, constraints) {
          final m = _GridMetrics(constraints.crossAxisExtent, scaler);
          return SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: m.columns,
              mainAxisSpacing: _GridMetrics.spacing,
              crossAxisSpacing: _GridMetrics.spacing,
              mainAxisExtent: m.extent,
            ),
            itemCount: products.length,
            itemBuilder: (context, index) {
              final product = products[index];
              return ProductCard(
                key: ValueKey(product.barcode),
                product: product,
                action: cardActionBuilder?.call(product),
                price: cardPriceBuilder?.call(product),
              );
            },
          );
        },
      ),
    );
  }
}

/// Yukleme sirasinda kartlarin yerini tutan sade iskelet.
class _SkeletonGrid extends StatelessWidget {
  const _SkeletonGrid({required this.padding});

  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return SliverPadding(
      padding: padding,
      sliver: SliverLayoutBuilder(
        builder: (context, constraints) {
          final m = _GridMetrics(constraints.crossAxisExtent, scaler);
          return SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: m.columns,
              mainAxisSpacing: _GridMetrics.spacing,
              crossAxisSpacing: _GridMetrics.spacing,
              mainAxisExtent: m.extent,
            ),
            itemCount: m.columns * 2,
            itemBuilder: (context, index) => DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.sunken,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
            ),
          );
        },
      ),
    );
  }
}
