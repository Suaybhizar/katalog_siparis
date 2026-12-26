import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/barcode/scan_gate.dart';
import '../../../../core/barcode/scanned_barcode.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../application/scan_providers.dart';
import '../../domain/product.dart';
import '../widgets/product_artwork.dart';
import 'barcode_camera.dart';

/// Urun kartinin altindaki eylem (sepete ekleme). Is bitince onDone sonuc
/// metniyle cagrilir ve ekran siradaki barkodu bekler.
typedef ScanActionBuilder = Widget Function(
    Product product, ValueChanged<String> onDone);

/// Barkodla urun bulma: kamera (Android) ve elle giris (her yerde; USB
/// okuyucu da yazip Enter'a basar). Katalog sepeti bilmez (D-010); eylem ve
/// fiyat yuvalarini router doldurur.
class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({
    super.key,
    this.actions = const [],
    this.priceBuilder,
    this.actionBuilder,
  });

  final List<Widget> actions;
  final Widget Function(Product product)? priceBuilder;
  final ScanActionBuilder? actionBuilder;

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  final _gate = ScanGate();
  final _field = TextEditingController();
  final _focus = FocusNode();

  /// Yerlesim degisince (ekran donunce) kamera kapanip acilmasin.
  final _cameraKey = GlobalKey();
  String? _fieldError;

  /// Son eklemenin sonucu. SnackBar degil: alttaki "Sepete ekle" ve sepetteki
  /// gonder dugmesini ortuyordu.
  String? _lastResult;

  @override
  void dispose() {
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Aranan veya karti acik urun varken kamera yenisini almaz; yarim kalan
  /// adet kaybolmasin. Bulunamadi ve hata durumunda yeni okuma alinir.
  bool get _busy {
    final active = ref.read(activeBarcodeProvider);
    if (active == null) return false;
    final result = ref.read(scannedProductProvider(active));
    return result.isLoading || result.valueOrNull != null;
  }

  void _onCameraRead(String raw) {
    if (!mounted) return;
    final code = barcodeFromScan(raw);
    if (code == null) return;
    if (!_gate.accept(code, DateTime.now(), blocked: _busy)) return;
    HapticFeedback.mediumImpact();
    _search(code);
  }

  void _onSubmitted() {
    final code = _field.text.trim();
    final error = barcodeError(code);
    setState(() => _fieldError = error);
    if (error == null) _search(code);
    if (error != null || !_hasCamera) {
      _refocus();
    } else {
      _focus.unfocus(); // telefonda klavye karti kapatmasin
    }
  }

  void _search(String code) {
    if (_fieldError != null) setState(() => _fieldError = null);
    // Ayni barkod yeniden aranirsa (hata veya bulunamadi) tekrar istenir.
    if (ref.read(activeBarcodeProvider) == code && !_busy) {
      ref.invalidate(scannedProductProvider(code));
    }
    ref.read(activeBarcodeProvider.notifier).state = code;
  }

  void _done([String? result]) {
    setState(() => _lastResult = result);
    ref.read(activeBarcodeProvider.notifier).state = null;
    _field.clear();
    if (!_hasCamera) _refocus();
  }

  bool get _hasCamera => ref.read(barcodeCameraProvider) != null;

  /// USB okuyucunun sonraki barkodu eskisinin yerine yazilsin diye metin
  /// secili kalir.
  void _refocus() {
    _focus.requestFocus();
    _field.selection =
        TextSelection(baseOffset: 0, extentOffset: _field.text.length);
  }

  @override
  Widget build(BuildContext context) {
    final camera = ref.watch(barcodeCameraProvider);
    final active = ref.watch(activeBarcodeProvider);

    final panel = SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ManualEntry(
            controller: _field,
            focusNode: _focus,
            autofocus: camera == null,
            error: _fieldError,
            onSubmitted: _onSubmitted,
          ),
          const SizedBox(height: AppSpace.lg),
          if (active == null) ...[
            if (_lastResult case final result?) _Added(text: result),
            _Hint(
              text: camera == null
                  ? 'Barkodu yazıp Enter\'a basın veya barkod okuyucuyla '
                      'okutun.'
                  : 'Barkodu kameraya gösterin veya yukarıya yazın.',
            ),
          ] else
            _Result(
              key: ValueKey(active),
              barcode: active,
              priceBuilder: widget.priceBuilder,
              actionBuilder: widget.actionBuilder,
              onDone: _done,
            ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        // Web'de adresle acilinca geri gidilecek ekran yoktur.
        leading: context.canPop()
            ? null
            : IconButton(
                tooltip: 'Kataloğa dön',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => context.go('/'),
              ),
        title: Text(camera == null ? 'Barkod gir' : 'Barkod okut'),
        actions: widget.actions,
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (camera == null) {
              return Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: panel,
                ),
              );
            }
            final view =
                KeyedSubtree(key: _cameraKey, child: camera(_onCameraRead));
            if (constraints.maxWidth >= Breakpoints.medium) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: view),
                  SizedBox(
                    width: (constraints.maxWidth * 0.45).clamp(280.0, 420.0),
                    child: panel,
                  ),
                ],
              );
            }
            // Klavye acilinca yukseklik azalir, kamera da kuculur.
            return Column(
              children: [
                SizedBox(height: constraints.maxHeight * 0.4, child: view),
                Expanded(child: panel),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ManualEntry extends StatelessWidget {
  const _ManualEntry({
    required this.controller,
    required this.focusNode,
    required this.autofocus,
    required this.error,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool autofocus;
  final String? error;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.search,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(maxBarcodeLength),
      ],
      // Odagi ekran yonetir; varsayilan davranis alani birakirdi.
      onEditingComplete: onSubmitted,
      decoration: InputDecoration(
        border: const OutlineInputBorder(),
        labelText: 'Barkod',
        errorText: error,
        errorMaxLines: 2,
        suffixIcon: IconButton(
          tooltip: 'Ürünü bul',
          icon: const Icon(Icons.search_rounded),
          onPressed: onSubmitted,
        ),
      ),
    );
  }
}

class _Result extends ConsumerWidget {
  const _Result({
    super.key,
    required this.barcode,
    required this.onDone,
    this.priceBuilder,
    this.actionBuilder,
  });

  final String barcode;
  final void Function([String? result]) onDone;
  final Widget Function(Product product)? priceBuilder;
  final ScanActionBuilder? actionBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(scannedProductProvider(barcode)).when(
          skipLoadingOnRefresh: false,
          loading: () => const Padding(
            padding: EdgeInsets.all(AppSpace.xl),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => _Message(
            icon: Icons.cloud_off_rounded,
            title: 'Ürün aranamadı',
            message: apiErrorMessage(error),
            actionLabel: 'Tekrar dene',
            onAction: () => ref.invalidate(scannedProductProvider(barcode)),
          ),
          data: (product) => product == null
              ? _Message(
                  icon: Icons.search_off_rounded,
                  title: 'Ürün bulunamadı',
                  message: '$barcode barkodlu bir ürün yok.',
                )
              : _ProductResult(
                  product: product,
                  price: priceBuilder?.call(product),
                  action: actionBuilder?.call(product, onDone),
                  onDone: onDone,
                ),
        );
  }
}

class _ProductResult extends StatelessWidget {
  const _ProductResult({
    required this.product,
    required this.onDone,
    this.price,
    this.action,
  });

  final Product product;
  final VoidCallback onDone;
  final Widget? price;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpace.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: SizedBox.square(
                  dimension: 72,
                  child: ProductArtwork(
                    product: product,
                    iconSize: 24,
                    thumbnail: true,
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(product.name, style: textTheme.titleMedium),
                    Text(
                      '${product.brand} · ${product.barcode}',
                      style: textTheme.bodySmall
                          ?.copyWith(color: AppColors.inkMuted),
                    ),
                    if (price != null) ...[
                      const SizedBox(height: AppSpace.xs),
                      price!,
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (action != null) ...[
            const SizedBox(height: AppSpace.lg),
            action!,
          ],
          const SizedBox(height: AppSpace.xs),
          TextButton(onPressed: onDone, child: const Text('Vazgeç')),
        ],
      ),
    );
  }
}

class _Added extends StatelessWidget {
  const _Added({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.lg),
        child: Semantics(
          liveRegion: true,
          child: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: AppColors.sage),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: Text(text)),
            ],
          ),
        ),
      );
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context)
            .textTheme
            .bodyMedium
            ?.copyWith(color: AppColors.inkMuted),
      );
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, size: 32, color: AppColors.plum),
        const SizedBox(height: AppSpace.sm),
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: AppSpace.xs),
        _Hint(text: message),
        if (actionLabel != null) ...[
          const SizedBox(height: AppSpace.md),
          FilledButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ],
    );
  }
}
