import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_error.dart';
import '../../domain/catalog_filters.dart';

typedef CatalogOption = ({int id, String label});

List<CatalogOption> brandOptions(List<Brand> brands) =>
    [for (final b in brands) (id: b.id, label: b.name)];

/// Alt kategoriler ust kategorisiyle yazilir: "Cilt Bakımı > Güneş Bakımı"
/// (Excel aktarimindaki yazimla ayni).
List<CatalogOption> categoryOptions(List<Category> categories) {
  final byId = {for (final c in categories) c.id: c};
  String path(Category c) {
    final names = [c.name];
    final seen = {c.id};
    var parent = byId[c.parentId];
    while (parent != null && seen.add(parent.id)) {
      names.insert(0, parent.name);
      parent = byId[parent.parentId];
    }
    return names.join(' > ');
  }

  return [for (final c in categories) (id: c.id, label: path(c))];
}

/// Marka/kategori secici: yukleniyor ve yuklenemedi durumlariyla.
class CatalogPicker extends StatelessWidget {
  const CatalogPicker({
    super.key,
    required this.label,
    required this.options,
    required this.onRetry,
    required this.value,
    required this.onChanged,
    this.emptyLabel,
    this.validator,
    this.enabled = true,
  });

  final String label;
  final AsyncValue<List<CatalogOption>> options;
  final VoidCallback onRetry;
  final int? value;
  final ValueChanged<int?> onChanged;

  /// Verilirse "hepsi" secenegi eklenir (filtre).
  final String? emptyLabel;
  final String? Function(int?)? validator;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final decoration = InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    );
    final list = options.valueOrNull;
    if (list == null) {
      if (options.hasError) {
        return InputDecorator(
          decoration: decoration.copyWith(
            errorText: '$label yüklenemedi: ${apiErrorMessage(options.error!)}',
            errorMaxLines: 3,
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: onRetry,
              child: const Text('Tekrar dene'),
            ),
          ),
        );
      }
      return InputDecorator(
        decoration: decoration,
        child: const LinearProgressIndicator(minHeight: 2),
      );
    }
    // Listede olmayan deger (arada silinmis) secili gosterilmez. Alan degeri
    // icinde tuttugu icin kayit listeden dusunce bastan kurulur.
    final missing = value != null && !list.any((o) => o.id == value);
    return DropdownButtonFormField<int?>(
      key: ValueKey(missing),
      initialValue: missing ? null : value,
      isExpanded: true,
      decoration: decoration,
      validator: validator,
      items: [
        if (emptyLabel != null)
          DropdownMenuItem(value: null, child: Text(emptyLabel!)),
        for (final o in list)
          DropdownMenuItem(
            value: o.id,
            child: Text(o.label, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: enabled ? onChanged : null,
    );
  }
}
