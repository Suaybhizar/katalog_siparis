import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../application/catalog_admin_providers.dart';
import '../../application/catalog_providers.dart';
import '../../domain/catalog_filters.dart';
import 'catalog_pickers.dart';

Future<void> showBrandDialog(BuildContext context, {Brand? existing}) =>
    showDialog<void>(
      context: context,
      builder: (_) => _EntryDialog(isCategory: false, brand: existing),
    );

Future<void> showCategoryDialog(BuildContext context, {Category? existing}) =>
    showDialog<void>(
      context: context,
      builder: (_) => _EntryDialog(isCategory: true, category: existing),
    );

/// Marka veya kategori ekleme/duzenleme/silme. Istek pencere acikken gider:
/// hata (ayni ad, kullanimda) pencerede gorunur, yazilanlar kaybolmaz.
class _EntryDialog extends ConsumerStatefulWidget {
  const _EntryDialog({required this.isCategory, this.brand, this.category});

  final bool isCategory;
  final Brand? brand;
  final Category? category;

  @override
  ConsumerState<_EntryDialog> createState() => _EntryDialogState();
}

class _EntryDialogState extends ConsumerState<_EntryDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(
      text: widget.brand?.name ?? widget.category?.name ?? '');
  late final _sortOrder =
      TextEditingController(text: '${widget.category?.sortOrder ?? 0}');
  late int? _parentId = widget.category?.parentId;

  Map<String, String> _serverErrors = const {};
  String? _error;
  bool _busy = false;
  bool _confirmingDelete = false;

  bool get _isNew => widget.brand == null && widget.category == null;
  String get _kind => widget.isCategory ? 'kategori' : 'marka';
  String get _title => widget.isCategory ? 'Kategori' : 'Marka';

  @override
  void dispose() {
    _name.dispose();
    _sortOrder.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    _clearErrors();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final actions = ref.read(catalogAdminActionsProvider);
    await _run(
      () => widget.isCategory
          ? actions.saveCategory(
              CategoryDraft(
                name: _name.text,
                parentId: _effectiveParentId,
                sortOrder: int.parse(_sortOrder.text.trim()),
              ),
              existing: widget.category,
            )
          : actions.saveBrand(_name.text, existing: widget.brand),
      _isNew ? '$_title eklendi.' : 'Kaydedildi.',
    );
  }

  /// Arada silinmis ust kategori secicide gorunmez; gonderilmez de.
  int? get _effectiveParentId {
    final all = ref.read(categoriesProvider).valueOrNull;
    return all == null || all.any((c) => c.id == _parentId) ? _parentId : null;
  }

  Future<void> _delete() async {
    if (_busy) return;
    _clearErrors();
    final actions = ref.read(catalogAdminActionsProvider);
    await _run(
      () => widget.isCategory
          ? actions.deleteCategory(widget.category!.id)
          : actions.deleteBrand(widget.brand!.id),
      '$_title silindi.',
    );
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(success)));
      Navigator.pop(context);
    } catch (error) {
      if (mounted) _showError(error);
    }
  }

  void _showError(Object error) {
    final message = apiErrorMessage(error);
    final duplicate = message == CatalogNameRules.duplicateBrandMessage ||
        message == CatalogNameRules.duplicateCategoryMessage;
    final fields = duplicate ? {'name': message} : {...apiFieldErrors(error)};
    // Liste yenilenince secici bastan kurulabilir; hatasi pencerede gorunur.
    if (fields.containsKey('parentId')) fields.clear();
    final stale = isConflict(error) && !duplicate && !_confirmingDelete;
    setState(() {
      _busy = false;
      _confirmingDelete = false;
      _serverErrors = fields;
      if (fields.isEmpty) {
        // Penceredeki surum eski: yeniden denemek hep ayni hatayi verir.
        _error = stale && !_isNew
            ? 'Bu kayıt başka bir işlemle değişti. Pencereyi kapatıp güncel '
                'haliyle yeniden açın.'
            : message;
      }
    });
    if (fields.isNotEmpty) _formKey.currentState?.validate();
    // Baskasi degistirmis veya silmis olabilir: liste guncellensin.
    if (!isConnectionError(error)) {
      ref.read(catalogAdminActionsProvider).refresh();
    }
  }

  void _clearErrors() {
    if (_serverErrors.isEmpty && _error == null) return;
    setState(() {
      _serverErrors = const {};
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        title: Text(_isNew ? 'Yeni $_kind' : '$_title düzenle'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 280, maxWidth: 420),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8), // etiket kirpilmasin
                _nameField(),
                if (widget.isCategory) ...[
                  const SizedBox(height: 16),
                  _parentField(),
                  const SizedBox(height: 16),
                  _sortField(),
                ],
                if (_confirmingDelete) ...[
                  const SizedBox(height: 16),
                  Text('Bu $_kind silinsin mi? Bu işlem geri alınamaz.'),
                ],
                if (_error case final error?) ...[
                  const SizedBox(height: 16),
                  Text(error, style: const TextStyle(color: AppColors.error)),
                ],
              ],
            ),
          ),
        ),
        actions: _confirmingDelete ? _deleteActions() : _editActions(),
      ),
    );
  }

  List<Widget> _editActions() => [
        if (!_isNew)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            onPressed: _busy
                ? null
                : () {
                    _clearErrors();
                    setState(() => _confirmingDelete = true);
                  },
            child: const Text('Sil'),
          ),
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_isNew ? 'Ekle' : 'Kaydet'),
        ),
      ];

  List<Widget> _deleteActions() => [
        TextButton(
          onPressed:
              _busy ? null : () => setState(() => _confirmingDelete = false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: _busy ? null : _delete,
          child: const Text('Evet, sil'),
        ),
      ];

  Widget _nameField() => TextFormField(
        controller: _name,
        autofocus: _isNew,
        enabled: !_busy && !_confirmingDelete,
        textInputAction:
            widget.isCategory ? TextInputAction.next : TextInputAction.done,
        decoration: InputDecoration(
          labelText: '$_title adı',
          errorMaxLines: 3,
          border: const OutlineInputBorder(),
        ),
        validator: (v) =>
            (widget.isCategory
                ? CatalogNameRules.categoryName(v)
                : CatalogNameRules.brandName(v)) ??
            _serverErrors['name'],
        onChanged: (_) => _clearErrors(),
        onFieldSubmitted: widget.isCategory ? null : (_) => _save(),
      );

  Widget _parentField() {
    final options = ref.watch(categoriesProvider).whenData((all) {
      // Kategori kendisinin veya alt kategorisinin altina tasinamaz.
      final own = widget.category == null
          ? const <int>{}
          : categoryWithDescendants(all, widget.category!.id);
      return [
        for (final o in categoryOptions(all))
          if (!own.contains(o.id)) o,
      ];
    });
    return CatalogPicker(
      label: 'Üst kategori',
      emptyLabel: 'Yok (ana kategori)',
      options: options,
      onRetry: () => ref.invalidate(categoriesProvider),
      value: _parentId,
      enabled: !_busy && !_confirmingDelete,
      onChanged: (v) {
        _clearErrors();
        setState(() => _parentId = v);
      },
    );
  }

  Widget _sortField() => TextFormField(
        controller: _sortOrder,
        enabled: !_busy && !_confirmingDelete,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: const InputDecoration(
          labelText: 'Sıra',
          helperText: 'Küçük olan önce gösterilir.',
          helperMaxLines: 2,
          errorMaxLines: 3,
          border: OutlineInputBorder(),
        ),
        validator: (v) =>
            CatalogNameRules.sortOrder(v) ?? _serverErrors['sortOrder'],
        onChanged: (_) => _clearErrors(),
      );
}
