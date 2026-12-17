import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/istanbul_time.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/status_view.dart';
import '../application/pricing_providers.dart';
import '../domain/price_list.dart';

const _listPath = '/admin/price-lists';

/// Fiyat listesi ekleme ([priceListId] null) veya duzenleme. Yalnizca admin.
class PriceListFormScreen extends ConsumerWidget {
  const PriceListFormScreen({super.key, this.priceListId});

  final int? priceListId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = priceListId;
    if (id == null) return const _PriceListForm(existing: null);
    return ref.watch(priceListProvider(id)).when(
          data: (list) => _PriceListForm(
            // Yenilenince (409 sonrasi) form yeni surumle bastan kurulur.
            key: ValueKey(list.rowVersion),
            existing: list,
          ),
          loading: () => Scaffold(
            appBar: AppBar(title: const Text('Fiyat listesi')),
            body: const Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => Scaffold(
            appBar: AppBar(title: const Text('Fiyat listesi')),
            body: StatusView(
              icon: Icons.error_outline_rounded,
              title: 'Fiyat listesi açılamadı',
              message: apiErrorMessage(error),
              actionLabel: 'Tekrar dene',
              onAction: () => ref.invalidate(priceListProvider(id)),
            ),
          ),
        );
  }
}

class _PriceListForm extends ConsumerStatefulWidget {
  const _PriceListForm({super.key, required this.existing});

  final PriceList? existing;

  @override
  ConsumerState<_PriceListForm> createState() => _PriceListFormState();
}

class _PriceListFormState extends ConsumerState<_PriceListForm> {
  final _formKey = GlobalKey<FormState>();

  late final _name = TextEditingController(text: widget.existing?.name);
  late bool _isDefault = widget.existing?.isDefault ?? false;

  /// Ekranda gun bazinda, iki uc dahil (Istanbul); kayitta UTC'ye cevrilir.
  late DateTime? _firstDay = ValidityRange.firstDay(widget.existing?.validFrom);
  late DateTime? _lastDay = ValidityRange.lastDay(widget.existing?.validTo);

  Map<String, String> _serverErrors = const {};
  bool _busy = false;

  bool get _isNew => widget.existing == null;

  /// Varsayilan liste dogrudan birakilamaz: baska liste varsayilan yapilir.
  bool get _defaultLocked => widget.existing?.isDefault ?? false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  PriceListDraft _draft() => PriceListDraft(
        name: _name.text,
        isDefault: _isDefault,
        validFrom: ValidityRange.fromUtc(_firstDay),
        validTo: ValidityRange.toUtc(_lastDay),
      );

  String? get _validityError =>
      PricingRules.validity(
        ValidityRange.fromUtc(_firstDay),
        ValidityRange.toUtc(_lastDay),
      ) ??
      _serverErrors['validTo'] ??
      _serverErrors['validFrom'];

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _serverErrors = const {});
    final valid = _formKey.currentState?.validate() ?? false;
    if (!valid || _validityError != null) return;

    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final saved = await ref
          .read(pricingActionsProvider)
          .saveList(_draft(), existing: widget.existing);
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(
          content: Text(_isNew ? 'Fiyat listesi eklendi.' : 'Kaydedildi.')));
      // Yeni listede sira fiyatlarda.
      context.go(_isNew ? '$_listPath/${saved.id}' : _listPath);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      final fields = apiFieldErrors(error);
      if (fields.isNotEmpty) {
        setState(() => _serverErrors = fields);
        _formKey.currentState?.validate();
        return;
      }
      final message = apiErrorMessage(error);
      if (isConflict(error)) {
        // Ad cakismasi da 409'dur: o durumda alan altinda gosterilir.
        if (message == PricingRules.duplicateNameMessage || _isNew) {
          setState(() => _serverErrors = {'name': message});
          _formKey.currentState?.validate();
        } else {
          await _showConflict(message);
        }
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  /// Baskasi listeyi degistirdi (RowVersion); guncel hal acikca sorulur.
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
      ref.invalidate(priceListProvider(widget.existing!.id));
    }
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (_busy || existing == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Fiyat listesi silinsin mi?'),
        content: Text('${existing.name} ve içindeki ${existing.itemCount} '
            'ürün fiyatı silinir. Geçmiş siparişlerdeki fiyatlar değişmez.'),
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
      await ref.read(pricingActionsProvider).deleteList(existing.id);
      if (!mounted) return;
      messenger.showSnackBar(
          const SnackBar(content: Text('Fiyat listesi silindi.')));
      context.go(_listPath);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      // Varsayilan veya musteriye atanmis liste: sunucu nedenini soyler.
      messenger.showSnackBar(SnackBar(content: Text(apiErrorMessage(error))));
    }
  }

  Future<void> _pickDay({required bool first}) async {
    final today = istanbulDateOf(DateTime.now());
    final current = first ? _firstDay : _lastDay;
    final initial = current ?? (first ? today : _firstDay ?? today);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(today.year - 5),
      lastDate: DateTime(today.year + 10),
      helpText: first ? 'İlk geçerli gün' : 'Son geçerli gün',
      cancelText: 'Vazgeç',
      confirmText: 'Seç',
    );
    if (picked == null || !mounted) return;
    final day = DateTime.utc(picked.year, picked.month, picked.day);
    setState(() {
      _serverErrors = const {};
      if (first) {
        _firstDay = day;
      } else {
        _lastDay = day;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final validityError = _validityError;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Yeni fiyat listesi' : existing!.name),
        actions: [
          if (!_isNew)
            IconButton(
              tooltip: _defaultLocked
                  ? 'Varsayılan liste silinemez'
                  : 'Fiyat listesini sil',
              icon: const Icon(Icons.delete_outline),
              onPressed: _busy || _defaultLocked ? null : _delete,
            ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                TextFormField(
                  controller: _name,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    labelText: 'Liste adı',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      PricingRules.name(v) ?? _serverErrors['name'],
                  onChanged: (_) {
                    if (_serverErrors.isNotEmpty) {
                      setState(() => _serverErrors = const {});
                    }
                  },
                ),
                const SizedBox(height: 16),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Varsayılan liste'),
                  subtitle: Text(_defaultLocked
                      ? 'Fiyat listesi atanmamış müşteriler bu listeyi '
                          'kullanır. Kaldırmak için başka bir listeyi '
                          'varsayılan yapın.'
                      : 'Fiyat listesi atanmamış müşteriler bu listeyi '
                          'kullanır. Mevcut varsayılan liste bırakılır.'),
                  value: _isDefault,
                  onChanged: _busy || _defaultLocked
                      ? null
                      : (v) => setState(() => _isDefault = v),
                ),
                if (_serverErrors['isDefault'] case final e?)
                  Text(e, style: const TextStyle(color: AppColors.error)),
                const SizedBox(height: 16),
                Text('Geçerlilik',
                    style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 4),
                const Text(
                  'Boş bırakılırsa sınır yoktur. Geçerli olmayan listedeki '
                  'fiyatlar kullanılmaz; müşteri varsayılan listeye veya '
                  'temel fiyata düşer.',
                  style: TextStyle(color: AppColors.inkMuted),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    _DayField(
                      label: 'İlk geçerli gün',
                      value: _firstDay,
                      enabled: !_busy,
                      onPick: () => _pickDay(first: true),
                      onClear: () => setState(() => _firstDay = null),
                    ),
                    _DayField(
                      label: 'Son geçerli gün',
                      value: _lastDay,
                      enabled: !_busy,
                      errorText: validityError,
                      onPick: () => _pickDay(first: false),
                      onClear: () => setState(() => _lastDay = null),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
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
                label: Text(_isNew ? 'Listeyi ekle' : 'Kaydet'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Gun secici alan: dokununca takvim, dolu ise temizle dugmesi.
class _DayField extends StatelessWidget {
  const _DayField({
    required this.label,
    required this.value,
    required this.enabled,
    required this.onPick,
    required this.onClear,
    this.errorText,
  });

  final String label;
  final DateTime? value;
  final bool enabled;
  final VoidCallback onPick;
  final VoidCallback onClear;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final day = value;
    return SizedBox(
      width: 280,
      child: InkWell(
        onTap: enabled ? onPick : null,
        borderRadius: BorderRadius.circular(4),
        child: InputDecorator(
          isEmpty: day == null,
          decoration: InputDecoration(
            labelText: label,
            hintText: 'Sınır yok',
            border: const OutlineInputBorder(),
            errorText: errorText,
            errorMaxLines: 2,
            prefixIcon: const Icon(Icons.event_outlined),
            suffixIcon: day == null || !enabled
                ? null
                : IconButton(
                    tooltip: '$label temizle',
                    icon: const Icon(Icons.close),
                    onPressed: onClear,
                  ),
          ),
          child: Text(
            day == null ? '' : formatIstanbulDate(istanbulDayStartUtc(day)),
          ),
        ),
      ),
    );
  }
}
