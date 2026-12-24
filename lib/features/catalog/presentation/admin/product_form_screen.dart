import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/formatting/money_input.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/product_image.dart';
import '../../../../core/widgets/status_view.dart';
import '../../application/catalog_providers.dart';
import '../../application/product_admin_providers.dart';
import '../../domain/admin_product.dart';
import '../widgets/product_image_upload_button.dart';
import 'catalog_pickers.dart';

const _listPath = '/admin/products';

/// Urun ekleme ([productId] null) veya duzenleme. Yalnizca admin.
class ProductFormScreen extends ConsumerWidget {
  const ProductFormScreen({super.key, this.productId});

  final int? productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = productId;
    if (id == null) return const _ProductForm(existing: null);

    final provider = adminProductProvider(id);
    return ref.watch(provider).when(
          data: (product) => _ProductForm(
            // Yenilenince (409 sonrasi) form yeni surumle bastan kurulur.
            key: ValueKey((product.id, product.rowVersion)),
            existing: product,
          ),
          loading: () => Scaffold(
            appBar: AppBar(title: const Text('Ürün')),
            body: const Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => Scaffold(
            appBar: AppBar(title: const Text('Ürün')),
            body: StatusView(
              icon: Icons.error_outline_rounded,
              title: 'Ürün açılamadı',
              message: apiErrorMessage(error),
              actionLabel: 'Tekrar dene',
              onAction: () => ref.invalidate(provider),
            ),
          ),
        );
  }
}

class _ProductForm extends ConsumerStatefulWidget {
  const _ProductForm({super.key, required this.existing});

  final AdminProduct? existing;

  @override
  ConsumerState<_ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends ConsumerState<_ProductForm> {
  final _formKey = GlobalKey<FormState>();

  /// Duzenlenen kayit; gorsel yuklenince yeni surumuyle degisir.
  late AdminProduct? _existing = widget.existing;

  late final _barcode = TextEditingController(text: _existing?.barcode);
  late final _name = TextEditingController(text: _existing?.name);
  late final _unit =
      TextEditingController(text: _existing?.unit ?? ProductRules.defaultUnit);
  late final _packSize =
      TextEditingController(text: '${_existing?.packSize ?? 1}');
  late final _vatRate = TextEditingController(
      text: '${_existing?.vatRate ?? ProductRules.defaultVatRate}');
  late final _price = TextEditingController(
      text:
          _existing == null ? '' : formatMoneyInput(_existing!.basePriceKurus));
  late int? _brandId = _existing?.brandId;
  late int? _categoryId = _existing?.categoryId;
  late bool _isActive = _existing?.isActive ?? true;

  /// Sunucunun alan bazli hatalari (400) ve kayitli barkod (409).
  Map<String, String> _serverErrors = const {};

  /// Kaydetme/silme surerken form kilitlenir (cift tiklama).
  bool _busy = false;

  bool get _isNew => _existing == null;

  @override
  void dispose() {
    for (final c in [_barcode, _name, _unit, _packSize, _vatRate, _price]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _serverErrors = const {});
    if (!(_formKey.currentState?.validate() ?? false)) return;

    // Secenekler yuklenmediyse secici formda yoktur, dogrulama onu gormez.
    final brandId = _brandId;
    final categoryId = _categoryId;
    if (brandId == null || categoryId == null) {
      _notify('Marka ve kategori seçilmelidir.');
      return;
    }

    final draft = ProductDraft(
      barcode: _barcode.text.trim(),
      name: _name.text.trim(),
      brandId: brandId,
      categoryId: categoryId,
      unit: _unit.text.trim(),
      packSize: int.parse(_packSize.text.trim()),
      vatRate: int.parse(_vatRate.text.trim()),
      basePriceKurus: parseMoneyInput(_price.text)!,
      isActive: _isActive,
    );

    setState(() => _busy = true);
    final wasNew = _isNew;
    try {
      final saved = await ref
          .read(productAdminActionsProvider)
          .save(draft, existing: _existing);
      if (!mounted) return;
      _notify(wasNew
          ? 'Ürün eklendi. Şimdi görsel yükleyebilirsiniz.'
          : 'Kaydedildi.');
      context.go(wasNew ? '$_listPath/${saved.id}' : _listPath);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      final fields = wasNew && isConflict(error)
          ? {'barcode': apiErrorMessage(error)}
          : apiFieldErrors(error);
      if (fields.isNotEmpty) {
        setState(() => _serverErrors = fields);
        _formKey.currentState?.validate();
        // Formda karsiligi olmayan alan sessiz kalmasin.
        if (!fields.keys.any(_fieldNames.contains)) {
          _notify(apiErrorMessage(error));
        }
        return;
      }
      if (isConflict(error)) {
        await _showConflict(apiErrorMessage(error));
        return;
      }
      _notify(apiErrorMessage(error));
    }
  }

  static const _fieldNames = {
    'barcode',
    'name',
    'brandId',
    'categoryId',
    'unit',
    'packSize',
    'vatRate',
    'basePrice',
  };

  void _notify(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));

  /// Baskasi kaydi degistirdi (RowVersion). Kullanicinin degisiklikleri
  /// kaybolacagi icin acikca sorulur.
  Future<void> _showConflict(String message) async {
    final reload = await _confirm(
      title: 'Kayıt değişmiş',
      content: '$message\n\nGüncel bilgileri yüklerseniz bu formdaki '
          'değişiklikleriniz kaybolur.',
      action: 'Güncel hali yükle',
    );
    if (reload && mounted) {
      ref.invalidate(adminProductProvider(_existing!.id));
    }
  }

  Future<bool> _confirm({
    required String title,
    required String content,
    required String action,
    Color? color,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(content),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: color),
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _delete() async {
    final existing = _existing;
    if (_busy || existing == null) return;
    final confirmed = await _confirm(
      title: 'Ürün silinsin mi?',
      content: '${existing.name} (${existing.barcode}) katalogdan kaldırılır. '
          'Geçmiş siparişler korunur; aynı barkodla yeniden eklenirse kayıt '
          'geri gelir.',
      action: 'Sil',
      color: AppColors.error,
    );
    if (!confirmed || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(productAdminActionsProvider).delete(existing.id);
      if (!mounted) return;
      _notify('Ürün silindi.');
      context.go(_listPath);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      _notify(apiErrorMessage(error));
    }
  }

  /// Gorsel yukleme urunun surumunu degistirir. Formdaki kaydedilmemis
  /// degisiklikler korunarak yeni surum alinir; arada baskasi alanlari da
  /// degistirdiyse eski surum kalir ve kaydederken 409 uyarisi cikar.
  Future<void> _onImageUploaded() async {
    final before = _existing!;
    ref.invalidate(adminProductsProvider); // listedeki kucuk gorsel
    setState(() => _busy = true);
    try {
      final fresh =
          await ref.read(productAdminRepositoryProvider).getProduct(before.id);
      if (!mounted) return;
      if (fresh.toDraft().sameFieldsAs(before.toDraft())) {
        setState(() => _existing = fresh);
      }
    } catch (_) {
      // Gorsel yuklendi; surum alinamadiysa kaydetmede 409 uyarisi cikar.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _clearServerErrors() {
    if (_serverErrors.isNotEmpty) setState(() => _serverErrors = const {});
  }

  @override
  Widget build(BuildContext context) {
    final existing = _existing;
    return Scaffold(
      appBar: AppBar(
        title: Text(existing?.name ?? 'Yeni ürün'),
        actions: [
          if (!_isNew)
            IconButton(
              tooltip: 'Ürünü sil',
              icon: const Icon(Icons.delete_outline),
              onPressed: _busy ? null : _delete,
            ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          // Genis ekranda alanlar iki sutun.
          final twoColumns = constraints.maxWidth >= 720;
          Widget field(Widget child, {bool full = false}) => SizedBox(
                width: twoColumns && !full
                    ? (constraints.maxWidth.clamp(0, 840) - 48 - 16) / 2
                    : double.infinity,
                child: child,
              );

          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 840),
              child: Form(
                key: _formKey,
                // Tum alanlar hep agacta kalir: ListView ekran disindaki
                // alani atarsa dogrulama onu gormez.
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      if (existing != null) field(_image(existing), full: true),
                      field(_text(
                        controller: _barcode,
                        name: 'barcode',
                        label: 'Barkod',
                        readOnly: !_isNew,
                        helper: _isNew ? 'Sonradan değiştirilemez.' : null,
                        digitsOnly: true,
                        validator: _isNew ? ProductRules.barcode : null,
                      )),
                      field(_text(
                        controller: _name,
                        name: 'name',
                        label: 'Ürün adı',
                        validator: ProductRules.name,
                      )),
                      field(CatalogPicker(
                        label: 'Marka',
                        options:
                            ref.watch(brandsProvider).whenData(brandOptions),
                        onRetry: () => ref.invalidate(brandsProvider),
                        value: _brandId,
                        enabled: !_busy,
                        onChanged: (v) {
                          _clearServerErrors();
                          setState(() => _brandId = v);
                        },
                        validator: (v) => v == null
                            ? 'Marka seçilmelidir.'
                            : _serverErrors['brandId'],
                      )),
                      field(CatalogPicker(
                        label: 'Kategori',
                        options: ref
                            .watch(categoriesProvider)
                            .whenData(categoryOptions),
                        onRetry: () => ref.invalidate(categoriesProvider),
                        value: _categoryId,
                        enabled: !_busy,
                        onChanged: (v) {
                          _clearServerErrors();
                          setState(() => _categoryId = v);
                        },
                        validator: (v) => v == null
                            ? 'Kategori seçilmelidir.'
                            : _serverErrors['categoryId'],
                      )),
                      field(_text(
                        controller: _price,
                        name: 'basePrice',
                        label: 'Genel fiyat (KDV hariç)',
                        prefix: '₺ ',
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        validator: (v) => parseMoneyInput(v ?? '') == null
                            ? 'Geçerli bir fiyat girin (ör. 89,90).'
                            : null,
                      )),
                      field(_text(
                        controller: _vatRate,
                        name: 'vatRate',
                        label: 'KDV oranı',
                        prefix: '% ',
                        digitsOnly: true,
                        validator: ProductRules.vatRate,
                      )),
                      field(_text(
                        controller: _unit,
                        name: 'unit',
                        label: 'Birim',
                        validator: ProductRules.unit,
                      )),
                      field(_text(
                        controller: _packSize,
                        name: 'packSize',
                        label: 'Koli içi adet',
                        digitsOnly: true,
                        validator: ProductRules.packSize,
                      )),
                      field(
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Aktif'),
                          subtitle: const Text(
                              'Pasif ürün katalogda görünmez, sipariş '
                              'edilemez.'),
                          value: _isActive,
                          onChanged: _busy
                              ? null
                              : (v) => setState(() => _isActive = v),
                        ),
                        full: true,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
      // Kaydet hep gorunur: telefonda en alta kaydirmak gerekmez.
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            // heightFactor: cubuk yalnizca dugme kadar yer kaplar.
            child: Align(
              alignment: Alignment.centerRight,
              heightFactor: 1,
              child: FilledButton.icon(
                onPressed: _busy ? null : _save,
                icon: _busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check),
                label: Text(_isNew ? 'Ürünü ekle' : 'Kaydet'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _image(AdminProduct product) => Center(
        child: SizedBox(
          width: 240,
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox.square(
                  dimension: 160,
                  child: ProductImage(imageUrl: product.imageUrl),
                ),
              ),
              const SizedBox(height: 12),
              ProductImageUploadButton(
                barcode: product.barcode,
                onUploaded: _onImageUploaded,
              ),
            ],
          ),
        ),
      );

  Widget _text({
    required TextEditingController controller,
    required String name,
    required String label,
    String? Function(String?)? validator,
    bool readOnly = false,
    bool digitsOnly = false,
    String? helper,
    String? prefix,
    TextInputType? keyboardType,
  }) =>
      TextFormField(
        controller: controller,
        enabled: !readOnly && !_busy,
        keyboardType: digitsOnly ? TextInputType.number : keyboardType,
        inputFormatters:
            digitsOnly ? [FilteringTextInputFormatter.digitsOnly] : null,
        decoration: InputDecoration(
          labelText: label,
          helperText: helper,
          prefixText: prefix,
          errorMaxLines: 3,
          border: const OutlineInputBorder(),
        ),
        validator: (v) => validator?.call(v) ?? _serverErrors[name],
        // Sunucu hatasi alan degisince kalkar.
        onChanged: (_) => _clearServerErrors(),
      );
}
