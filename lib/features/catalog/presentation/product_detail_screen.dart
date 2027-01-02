import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/price_format.dart';
import '../../../core/text/turkish_text.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/status_view.dart';
import '../../auth/application/auth_controller.dart';
import '../application/catalog_providers.dart';
import '../domain/product.dart';
import 'widgets/category_style.dart';
import 'widgets/product_artwork.dart';
import 'widgets/product_image_upload_button.dart';

/// Urun detay ekrani.
///
/// >= Breakpoints.detailTwoColumn (840 px): gorsel solda, bilgiler sagda.
/// Daha dar: gorsel ustte, bilgiler altta.
class ProductDetailScreen extends ConsumerWidget {
  const ProductDetailScreen({
    super.key,
    required this.barcode,
    this.actionsBuilder,
  });

  final String barcode;

  /// Fiyat kartinin altinda gosterilecek eylemler (ornek: adet secici,
  /// sepete ekle). Siparis ozelligi bu yuvayi doldurur.
  final Widget Function(BuildContext context, Product product)? actionsBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final product = ref.watch(productByBarcodeProvider(barcode));
    // Yalnizca arayuz icin; asil yetki sunucuda.
    final isAdmin = ref.watch(currentUserProvider)?.role.isAdmin ?? false;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: product.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.plum),
          ),
          error: (error, _) => StatusView(
            icon: Icons.cloud_off_rounded,
            title: 'Ürün yüklenemedi',
            message: 'Bağlantınızı kontrol edip tekrar deneyin.',
            actionLabel: 'Tekrar dene',
            onAction: () => ref.invalidate(productByBarcodeProvider(barcode)),
          ),
          data: (p) => p == null
              ? StatusView(
                  icon: Icons.inventory_2_outlined,
                  title: 'Ürün bulunamadı',
                  message: '$barcode barkodlu ürün katalogda yok.',
                  actionLabel: 'Kataloğa dön',
                  onAction: () => context.go('/'),
                )
              : _ProductDetail(
                  product: p,
                  canUploadImage: isAdmin,
                  actions: actionsBuilder?.call(context, p),
                ),
        ),
      ),
    );
  }
}

class _ProductDetail extends StatefulWidget {
  const _ProductDetail({
    required this.product,
    required this.canUploadImage,
    this.actions,
  });

  final Product product;
  final bool canUploadImage;
  final Widget? actions;

  @override
  State<_ProductDetail> createState() => _ProductDetailState();
}

class _ProductDetailState extends State<_ProductDetail> {
  /// Dar/genis yerlesim degisince (ekran donmesi) suren yuklemenin
  /// kilidi kaybolmasin.
  final _uploadKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final actions = widget.actions;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= Breakpoints.detailTwoColumn;
        final hPad = constraints.maxWidth < Breakpoints.medium
            ? AppSpace.lg
            : AppSpace.xxl;

        final image = ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: AspectRatio(
            // Telefonda gorsel ekrani kaplamasin diye biraz yatay.
            aspectRatio: wide ? 1 : 4 / 3,
            child: Hero(
              tag: 'product-${product.barcode}',
              child: ProductArtwork(product: product, iconSize: 72),
            ),
          ),
        );

        final artwork = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            image,
            if (widget.canUploadImage) ...[
              const SizedBox(height: AppSpace.md),
              ProductImageUploadButton(
                key: _uploadKey,
                barcode: product.barcode,
              ),
            ],
          ],
        );

        final info = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _TitleBlock(product: product),
            const SizedBox(height: AppSpace.xl),
            _PriceCard(product: product),
            if (actions != null) ...[
              const SizedBox(height: AppSpace.lg),
              actions,
            ],
            const SizedBox(height: AppSpace.xl),
            _SpecTable(product: product),
          ],
        );

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(hPad, AppSpace.md, hPad, AppSpace.xxxl),
          child: Center(
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: Breakpoints.detailMaxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TopBar(category: product.category),
                  SizedBox(height: wide ? AppSpace.xl : AppSpace.md),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 5, child: artwork),
                        const SizedBox(width: AppSpace.xxxl),
                        Expanded(flex: 6, child: info),
                      ],
                    )
                  else ...[
                    artwork,
                    const SizedBox(height: AppSpace.xl),
                    info,
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Geri dugmesi + "Katalog / Kategori" konum satiri.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.category});

  final String category;

  void _back(BuildContext context) =>
      context.canPop() ? context.pop() : context.go('/');

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        IconButton.outlined(
          tooltip: 'Geri',
          onPressed: () => _back(context),
          icon: const Icon(Icons.arrow_back_rounded, size: 20),
          style: IconButton.styleFrom(
            foregroundColor: AppColors.ink,
            backgroundColor: AppColors.surface,
            side: const BorderSide(color: AppColors.line),
          ),
        ),
        const SizedBox(width: AppSpace.md),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Katalog',
                  style:
                      textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted),
                ),
                TextSpan(
                  text: '  /  ',
                  style:
                      textTheme.bodyMedium?.copyWith(color: AppColors.inkFaint),
                ),
                TextSpan(text: category, style: textTheme.titleSmall),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _TitleBlock extends StatelessWidget {
  const _TitleBlock({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final style = CategoryStyle.of(product.category);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          turkishToUpperCase(product.brand),
          style: textTheme.labelSmall?.copyWith(color: AppColors.clay),
        ),
        const SizedBox(height: AppSpace.sm),
        Text(product.name, style: textTheme.headlineMedium),
        const SizedBox(height: AppSpace.md),
        Wrap(
          spacing: AppSpace.sm,
          runSpacing: AppSpace.sm,
          children: [
            _Tag(
              icon: style.icon,
              label: product.category,
              background: style.background,
              foreground: style.foreground,
            ),
            if (product.unitsPerCase != null)
              _Tag(
                icon: Icons.inventory_2_outlined,
                label: 'Koli içi ${product.unitsPerCase} adet',
                background: AppColors.champagneSoft,
                foreground: AppColors.champagne,
              ),
          ],
        ),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: foreground),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context)
                .textTheme
                .labelMedium
                ?.copyWith(color: foreground, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// Toptanci icin asil onemli bilgi: birim, KDV dahil ve koli fiyati.
class _PriceCard extends StatelessWidget {
  const _PriceCard({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final units = product.unitsPerCase;
    return Container(
      padding: const EdgeInsets.all(AppSpace.xl),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('BİRİM FİYAT', style: textTheme.labelSmall),
          const SizedBox(height: AppSpace.sm),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: formatKurus(product.priceKurus),
                  style: textTheme.headlineMedium?.copyWith(
                    fontFamily: AppTheme.sans,
                    fontWeight: FontWeight.w700,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
                TextSpan(
                  text: ' + KDV',
                  style:
                      textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          const Divider(height: 1, color: AppColors.line),
          const SizedBox(height: AppSpace.md),
          _PriceRow(
            label: 'KDV dahil (%${product.vatRate})',
            value: formatKurus(product.priceWithVatKurus),
          ),
          if (units != null)
            _PriceRow(
              label: 'Koli fiyatı ($units adet, KDV hariç)',
              value: formatKurus(product.priceKurus * units),
              emphasize: true,
            ),
        ],
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted),
            ),
          ),
          Text(
            value,
            style: textTheme.titleMedium?.copyWith(
              fontFeatures: AppTheme.tabularFigures,
              color: emphasize ? AppColors.plum : AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _SpecTable extends StatelessWidget {
  const _SpecTable({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Ürün bilgileri', style: textTheme.headlineSmall),
        const SizedBox(height: AppSpace.md),
        _SpecRow(label: 'Barkod', child: _BarcodeValue(product.barcode)),
        _SpecRow(label: 'Marka', child: Text(product.brand)),
        _SpecRow(label: 'Kategori', child: Text(product.category)),
        if (product.unitsPerCase != null)
          _SpecRow(
            label: 'Koli içi',
            child: Text('${product.unitsPerCase} adet'),
          ),
        _SpecRow(
          label: 'KDV oranı',
          last: true,
          child: Text('%${product.vatRate}'),
        ),
      ],
    );
  }
}

class _SpecRow extends StatelessWidget {
  const _SpecRow({required this.label, required this.child, this.last = false});

  final String label;
  final Widget child;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      decoration: BoxDecoration(
        border: Border(
          top: const BorderSide(color: AppColors.line),
          bottom:
              last ? const BorderSide(color: AppColors.line) : BorderSide.none,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: AppColors.inkMuted),
            ),
          ),
          Expanded(
            child: DefaultTextStyle.merge(
              style: Theme.of(context).textTheme.bodyMedium,
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

/// Barkod: sabit genislikli yazi + panoya kopyalama.
/// Depoda el terminaline ya da muhasebe programina yapistirmak icin.
class _BarcodeValue extends StatelessWidget {
  const _BarcodeValue(this.barcode);

  final String barcode;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Flexible(child: SelectableText(barcode, style: AppTheme.monoStyle)),
        IconButton(
          tooltip: 'Barkodu kopyala',
          icon: const Icon(Icons.copy_rounded, size: 18),
          color: AppColors.inkMuted,
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: barcode));
            if (!context.mounted) return;
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: const Text('Barkod kopyalandı'),
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: AppColors.ink,
                  width: 280,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                ),
              );
          },
        ),
      ],
    );
  }
}
