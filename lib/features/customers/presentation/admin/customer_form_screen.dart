import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/status_view.dart';
import '../../application/customer_admin_providers.dart';
import '../../domain/customer_detail.dart';

const _listPath = '/admin/customers';

/// Musteri ekleme ([customerId] null) veya duzenleme. Yalnizca admin.
class CustomerFormScreen extends ConsumerWidget {
  const CustomerFormScreen({super.key, this.customerId});

  final String? customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = customerId;
    if (id == null) {
      return const _CustomerForm(existing: null);
    }
    final detail = ref.watch(customerDetailProvider(id));
    return detail.when(
      data: (customer) => _CustomerForm(
        // Yenilenince (409 sonrasi) form yeni surumle bastan kurulur.
        key: ValueKey(customer.rowVersion),
        existing: customer,
      ),
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Müşteri')),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: const Text('Müşteri')),
        body: StatusView(
          icon: Icons.error_outline_rounded,
          title: 'Müşteri açılamadı',
          message: apiErrorMessage(error),
          actionLabel: 'Tekrar dene',
          onAction: () => ref.invalidate(customerDetailProvider(id)),
        ),
      ),
    );
  }
}

class _CustomerForm extends ConsumerStatefulWidget {
  const _CustomerForm({super.key, required this.existing});

  final CustomerDetail? existing;

  @override
  ConsumerState<_CustomerForm> createState() => _CustomerFormState();
}

class _CustomerFormState extends ConsumerState<_CustomerForm> {
  final _formKey = GlobalKey<FormState>();

  late final CustomerDraft _initial =
      widget.existing?.toDraft() ?? const CustomerDraft(code: '', name: '');

  late final _code = TextEditingController(text: _initial.code);
  late final _name = TextEditingController(text: _initial.name);
  late final _taxNumber = TextEditingController(text: _initial.taxNumber);
  late final _taxOffice = TextEditingController(text: _initial.taxOffice);
  late final _phone = TextEditingController(text: _initial.phone);
  late final _email = TextEditingController(text: _initial.email);
  late final _address = TextEditingController(text: _initial.address);
  late final _city = TextEditingController(text: _initial.city);
  late int? _priceListId = _initial.priceListId;
  late int? _salesRepUserId = _initial.salesRepUserId;
  late bool _isActive = _initial.isActive;

  /// Sunucunun alan bazli dogrulama hatalari (400).
  Map<String, String> _serverErrors = const {};

  /// Kaydetme/silme surerken dugmeler kilitlenir (cift tiklama).
  bool _busy = false;

  bool get _isNew => widget.existing == null;

  @override
  void dispose() {
    for (final c in [
      _code,
      _name,
      _taxNumber,
      _taxOffice,
      _phone,
      _email,
      _address,
      _city,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  CustomerDraft _draft() => CustomerDraft(
        code: _code.text,
        name: _name.text,
        taxNumber: _taxNumber.text,
        taxOffice: _taxOffice.text,
        phone: _phone.text,
        email: _email.text,
        address: _address.text,
        city: _city.text,
        priceListId: _priceListId,
        salesRepUserId: _salesRepUserId,
        isActive: _isActive,
      );

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _serverErrors = const {});
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(customerAdminActionsProvider)
          .save(_draft(), existing: widget.existing);
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(_isNew ? 'Müşteri eklendi.' : 'Kaydedildi.')),
      );
      context.go(_listPath);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      final fields = apiFieldErrors(error);
      if (fields.isNotEmpty) {
        setState(() => _serverErrors = fields);
        _formKey.currentState?.validate();
        return;
      }
      if (!_isNew && isConflict(error)) {
        await _showConflict(apiErrorMessage(error));
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text(apiErrorMessage(error))));
    }
  }

  /// Baskasi kaydi degistirdi (RowVersion). Kullanici guncel hali yukler;
  /// kendi degisiklikleri kaybolur, bu yuzden acikca sorulur.
  Future<void> _showConflict(String message) async {
    final reload = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kayıt değişmiş'),
        content: Text('$message\n\nGüncel bilgileri yüklerseniz bu formdaki '
            'değişiklikleriniz kaybolur.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Güncel hali yükle'),
          ),
        ],
      ),
    );
    if (reload == true && mounted) {
      ref.invalidate(customerDetailProvider(widget.existing!.id));
    }
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (_busy || existing == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Müşteri silinsin mi?'),
        content: Text(
            '${existing.name} (${existing.code}) listeden kaldırılır. '
            'Geçmiş siparişleri korunur; aynı kodla yeniden eklenirse kayıt '
            'geri gelir.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(customerAdminActionsProvider).delete(existing.id);
      if (!mounted) return;
      messenger.showSnackBar(const SnackBar(content: Text('Müşteri silindi.')));
      context.go(_listPath);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text(apiErrorMessage(error))));
    }
  }

  String? _withServer(String field, String? local) =>
      local ?? _serverErrors[field];

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Yeni müşteri' : existing!.name),
        actions: [
          if (!_isNew)
            IconButton(
              tooltip: 'Müşteriyi sil',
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
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: [
                        field(_text(
                          controller: _code,
                          label: 'Müşteri kodu',
                          enabled: _isNew,
                          helper: _isNew ? 'Sonradan değiştirilemez.' : null,
                          validator: (v) => _withServer(
                              'code', _isNew ? CustomerRules.code(v) : null),
                        )),
                        field(_text(
                          controller: _name,
                          label: 'Unvan',
                          validator: (v) =>
                              _withServer('title', CustomerRules.name(v)),
                        )),
                        field(_text(
                          controller: _taxNumber,
                          label: 'Vergi no (VKN/TCKN)',
                          keyboardType: TextInputType.number,
                          validator: (v) => _withServer(
                              'taxNumber', CustomerRules.taxNumber(v)),
                        )),
                        field(_text(
                          controller: _taxOffice,
                          label: 'Vergi dairesi',
                          validator: (v) => _withServer('taxOffice',
                              CustomerRules.maxLength(100, 'Vergi dairesi')(v)),
                        )),
                        field(_text(
                          controller: _phone,
                          label: 'Telefon',
                          keyboardType: TextInputType.phone,
                          validator: (v) => _withServer('phone',
                              CustomerRules.maxLength(20, 'Telefon')(v)),
                        )),
                        field(_text(
                          controller: _email,
                          label: 'E-posta',
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) =>
                              _withServer('email', CustomerRules.email(v)),
                        )),
                        field(_text(
                          controller: _city,
                          label: 'Şehir',
                          validator: (v) => _withServer(
                              'city', CustomerRules.maxLength(50, 'Şehir')(v)),
                        )),
                        field(
                            _text(
                              controller: _address,
                              label: 'Adres',
                              maxLines: 3,
                              validator: (v) => _withServer('address',
                                  CustomerRules.maxLength(500, 'Adres')(v)),
                            ),
                            full: true),
                        field(_PriceListPicker(
                          value: _priceListId,
                          currentName: existing?.priceListName,
                          errorText: _serverErrors['priceListId'],
                          onChanged: (v) => setState(() => _priceListId = v),
                        )),
                        field(_SalesRepPicker(
                          value: _salesRepUserId,
                          currentName: existing?.salesRepName,
                          errorText: _serverErrors['salesRepUserId'],
                          onChanged: (v) => setState(() => _salesRepUserId = v),
                        )),
                        field(
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Aktif'),
                            subtitle: const Text(
                                'Pasif müşteri sipariş için seçilemez.'),
                            value: _isActive,
                            onChanged: (v) => setState(() => _isActive = v),
                          ),
                          full: true,
                        ),
                        if (existing != null)
                          field(
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.sell_outlined),
                              title: const Text('Özel fiyatlar'),
                              subtitle: const Text('Bu müşteriye ürün bazında '
                                  'liste dışı fiyat ver.'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: _busy
                                  ? null
                                  : () => context
                                      .go('$_listPath/${existing.id}/prices'),
                            ),
                            full: true,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      // Kaydet hep gorunur: uzun formda telefonda en alta kaydirmak gerekmez.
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
                label: Text(_isNew ? 'Müşteriyi ekle' : 'Kaydet'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _text({
    required TextEditingController controller,
    required String label,
    String? Function(String?)? validator,
    bool enabled = true,
    String? helper,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) =>
      TextFormField(
        controller: controller,
        enabled: enabled && !_busy,
        maxLines: maxLines,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          helperText: helper,
          border: const OutlineInputBorder(),
        ),
        validator: validator,
        // Sunucu hatasi alan degisince kalkar.
        onChanged: (_) {
          if (_serverErrors.isNotEmpty) {
            setState(() => _serverErrors = const {});
          }
        },
      );
}

/// Secenekleri yukler; mevcut deger listede yoksa (pasif temsilci, silinmis
/// liste) da adiyla gosterilir ki form bozulmasin.
class _LookupPicker extends ConsumerWidget {
  const _LookupPicker({
    required this.provider,
    required this.label,
    required this.emptyLabel,
    required this.value,
    required this.currentName,
    required this.errorText,
    required this.onChanged,
  });

  final ProviderListenable<AsyncValue<List<LookupOption>>> provider;
  final String label;
  final String emptyLabel;
  final int? value;
  final String? currentName;
  final String? errorText;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final options = ref.watch(provider);
    return options.when(
      loading: () => InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        child: const LinearProgressIndicator(minHeight: 2),
      ),
      error: (error, _) => InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          errorText: '$label yüklenemedi: ${apiErrorMessage(error)}',
        ),
        child: const SizedBox.shrink(),
      ),
      data: (list) {
        final items = [...list];
        if (value != null && !items.any((o) => o.id == value)) {
          items.add(LookupOption(
            id: value!,
            name: currentName ?? '#$value',
            note: 'Pasif',
          ));
        }
        return DropdownButtonFormField<int?>(
          initialValue: value,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            errorText: errorText,
          ),
          items: [
            DropdownMenuItem(value: null, child: Text(emptyLabel)),
            for (final o in items)
              DropdownMenuItem(
                value: o.id,
                child: Text(
                  o.note == null ? o.name : '${o.name} (${o.note})',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: onChanged,
        );
      },
    );
  }
}

class _PriceListPicker extends StatelessWidget {
  const _PriceListPicker({
    required this.value,
    required this.currentName,
    required this.errorText,
    required this.onChanged,
  });

  final int? value;
  final String? currentName;
  final String? errorText;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) => _LookupPicker(
        provider: priceListOptionsProvider,
        label: 'Fiyat listesi',
        emptyLabel: 'Genel fiyat (varsayılan liste)',
        value: value,
        currentName: currentName,
        errorText: errorText,
        onChanged: onChanged,
      );
}

class _SalesRepPicker extends StatelessWidget {
  const _SalesRepPicker({
    required this.value,
    required this.currentName,
    required this.errorText,
    required this.onChanged,
  });

  final int? value;
  final String? currentName;
  final String? errorText;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) => _LookupPicker(
        provider: salesRepOptionsProvider,
        label: 'Satış temsilcisi',
        emptyLabel: 'Atanmamış',
        value: value,
        currentName: currentName,
        errorText: errorText,
        onChanged: onChanged,
      );
}
