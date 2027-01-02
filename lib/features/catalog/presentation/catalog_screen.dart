import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/network/api_error.dart';
import '../../../core/widgets/status_view.dart';
import '../application/catalog_providers.dart';
import '../domain/catalog_filters.dart';
import '../domain/product.dart';
import '../domain/product_query.dart';
import 'scan/barcode_camera.dart';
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
    final catalog = ref.watch(catalogProvider);
    final hPad = EdgeInsets.symmetric(horizontal: horizontalPadding);
    final state = catalog.valueOrNull;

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
            child: _ResultBar(count: state?.totalCount),
          ),
        ),
        // Filtre degisince eski liste ekranda kalir, ustte ince cubuk doner.
        if (catalog.isLoading && catalog.hasValue)
          SliverPadding(
            padding: hPad.copyWith(bottom: AppSpace.sm),
            sliver: const SliverToBoxAdapter(
              child: LinearProgressIndicator(minHeight: 2),
            ),
          ),
        ...catalog.when(
          skipLoadingOnReload: true,
          loading: () => [_SkeletonGrid(padding: hPad)],
          error: (error, _) => [
            SliverFillRemaining(
              hasScrollBody: false,
              child: StatusView(
                icon: Icons.cloud_off_rounded,
                title: 'Ürünler yüklenemedi',
                message: 'Bağlantınızı kontrol edip tekrar deneyin.\n'
                    '${apiErrorMessage(error)}',
                actionLabel: 'Tekrar dene',
                onAction: () => ref.invalidate(catalogProvider),
              ),
            ),
          ],
          data: (data) => data.items.isEmpty
              ? [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: StatusView(
                      icon: Icons.search_off_rounded,
                      title: 'Ürün bulunamadı',
                      message: 'Farklı bir kelime deneyin ya da kategori '
                          've marka filtresini kaldırın.',
                      actionLabel: 'Filtreleri temizle',
                      onAction: () => clearCatalogFilters(ref),
                    ),
                  ),
                ]
              : [
                  _ProductGrid(
                    products: data.items,
                    padding: hPad,
                    // Son satirlara gelince sonraki sayfa istenir. Ilk sayfa
                    // ekrani doldurmasa da (genis ekran) calisir.
                    onNearEnd: data.hasMore && data.loadMoreError == null
                        ? () => ref.read(catalogProvider.notifier).loadMore()
                        : null,
                    cardActionBuilder: cardActionBuilder,
                    cardPriceBuilder: cardPriceBuilder,
                  ),
                  SliverPadding(
                    padding: hPad.copyWith(bottom: AppSpace.xxxl),
                    sliver: SliverToBoxAdapter(
                      child: _LoadMoreFooter(state: data),
                    ),
                  ),
                ],
        ),
      ],
    );
  }
}

/// Liste sonu: sonraki sayfa yukleniyor, yuklenemedi (tekrar dene) veya bos.
class _LoadMoreFooter extends ConsumerWidget {
  const _LoadMoreFooter({required this.state});

  final CatalogState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (state.loadingMore) {
      return const Padding(
        padding: EdgeInsets.all(AppSpace.lg),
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
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(
          children: [
            Text(
              'Diğer ürünler yüklenemedi. ${apiErrorMessage(state.loadMoreError!)}',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpace.sm),
            OutlinedButton.icon(
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Tekrar dene'),
              onPressed: () => ref.read(catalogProvider.notifier).loadMore(),
            ),
          ],
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

/// Sistem yazisi buyukse yan yana duran ogeler alt alta gecer; yoksa dar
/// ekranda baslik harf harf bolunuyor, siralama satiri tasiyordu.
bool _largeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 13;

class _Header extends StatelessWidget {
  const _Header({required this.actions});

  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'TOPTAN KATALOG',
          style: textTheme.labelSmall?.copyWith(color: AppColors.clay),
        ),
        const SizedBox(height: AppSpace.xs),
        Text('Katalog', style: textTheme.headlineMedium),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_largeText(context)) ...[
          title,
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: actions,
          ),
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [Expanded(child: title), ...actions],
          ),
        const SizedBox(height: AppSpace.lg),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: const Row(
            children: [
              Expanded(child: CatalogSearchField()),
              SizedBox(width: AppSpace.sm),
              _ScanButton(),
            ],
          ),
        ),
      ],
    );
  }
}

/// Barkod ekranini acar; kamera yoksa (web) orada barkod elle girilir.
class _ScanButton extends ConsumerWidget {
  const _ScanButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IconButton.filledTonal(
      tooltip: ref.watch(barcodeCameraProvider) == null
          ? 'Barkod gir'
          : 'Barkod okut',
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      style: IconButton.styleFrom(
        backgroundColor: AppColors.plumSoft,
        foregroundColor: AppColors.plum,
      ),
      icon: const Icon(Icons.barcode_reader),
      onPressed: () => context.push('/scan'),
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
    final categoryId = ref.watch(selectedCategoryProvider);
    final category = categoryId == null
        ? null
        : ref
            .watch(categoriesProvider)
            .valueOrNull
            ?.where((c) => c.id == categoryId)
            .firstOrNull
            ?.name;

    final summary = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: count == null ? '' : '$count ürün',
            style: textTheme.titleSmall,
          ),
          if (category != null)
            TextSpan(
              text: '  ·  $category',
              style: textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted),
            ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    final menus = [
      const _BrandMenu(),
      PopupMenuButton<ProductSort>(
        tooltip: 'Sırala',
        initialValue: sort,
        color: AppColors.surface,
        position: PopupMenuPosition.under,
        onSelected: (value) =>
            ref.read(catalogSortProvider.notifier).state = value,
        itemBuilder: (context) => [
          for (final option in ProductSort.values)
            PopupMenuItem(value: option, child: Text(option.label)),
        ],
        child: _MenuLabel(icon: Icons.swap_vert_rounded, text: sort.label),
      ),
    ];
    if (_largeText(context)) {
      return Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [summary, ...menus],
      );
    }
    return Row(children: [Expanded(child: summary), ...menus]);
  }
}

/// Marka filtresi. Markalar API'den; yuklenemezse menu gizlenir.
class _BrandMenu extends ConsumerWidget {
  const _BrandMenu();

  /// "Tum markalar" secenegi (PopupMenuButton null degeri secim saymaz).
  static const _all = -1;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brands = ref.watch(brandsProvider).valueOrNull;
    if (brands == null || brands.isEmpty) return const SizedBox.shrink();
    final selectedId = ref.watch(selectedBrandProvider);
    final selected = brands.where((b) => b.id == selectedId).firstOrNull;

    return PopupMenuButton<int>(
      tooltip: 'Marka',
      initialValue: selectedId ?? _all,
      color: AppColors.surface,
      position: PopupMenuPosition.under,
      onSelected: (value) => ref.read(selectedBrandProvider.notifier).state =
          value == _all ? null : value,
      itemBuilder: (context) => [
        const PopupMenuItem(value: _all, child: Text('Tüm markalar')),
        for (final Brand brand in brands)
          PopupMenuItem(value: brand.id, child: Text(brand.name)),
      ],
      child: _MenuLabel(
        icon: Icons.sell_outlined,
        text: selected?.name ?? 'Marka',
        highlighted: selected != null,
      ),
    );
  }
}

class _MenuLabel extends StatelessWidget {
  const _MenuLabel({
    required this.icon,
    required this.text,
    this.highlighted = false,
  });

  final IconData icon;
  final String text;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final color = highlighted ? AppColors.plum : AppColors.inkMuted;
    return ConstrainedBox(
      // Dokunma alani en az 48 dp (erisilebilirlik).
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: AppSpace.xs),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .labelLarge
                    ?.copyWith(color: highlighted ? AppColors.plum : null),
              ),
            ),
            const Icon(Icons.expand_more_rounded, size: 18),
          ],
        ),
      ),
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
    extent = tileWidth + scaler.scale(116) + 16;
  }

  static const double spacing = AppSpace.lg;
  final int columns;
  late final double extent;
}

class _ProductGrid extends StatelessWidget {
  const _ProductGrid({
    required this.products,
    required this.padding,
    this.onNearEnd,
    this.cardActionBuilder,
    this.cardPriceBuilder,
  });

  /// Sondan bu kadar oge kala sonraki sayfa istenir.
  static const _prefetchDistance = 8;

  final List<Product> products;
  final EdgeInsets padding;
  final VoidCallback? onNearEnd;
  final ProductWidgetBuilder? cardActionBuilder;
  final ProductWidgetBuilder? cardPriceBuilder;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return SliverPadding(
      padding: padding.copyWith(bottom: AppSpace.lg),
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
              if (onNearEnd != null &&
                  index >= products.length - _prefetchDistance) {
                // Build sirasinda durum degistirilmez; is bir sonraki adimda.
                // loadMore ayni anda tek istek gonderir.
                Future.microtask(onNearEnd!);
              }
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
