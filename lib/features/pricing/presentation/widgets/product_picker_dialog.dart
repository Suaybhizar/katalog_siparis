import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/formatting/price_format.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/widgets/status_view.dart';
import '../../application/pricing_providers.dart';
import '../../domain/price_list.dart';

/// Fiyat girilecek urunu sectirir (ad, marka veya barkodla sunucuda arama).
Future<ProductOption?> showProductPicker(BuildContext context) =>
    showDialog<ProductOption>(
      context: context,
      builder: (context) => const _ProductPickerDialog(),
    );

class _ProductPickerDialog extends ConsumerStatefulWidget {
  const _ProductPickerDialog();

  static const debounce = Duration(milliseconds: 300);

  @override
  ConsumerState<_ProductPickerDialog> createState() =>
      _ProductPickerDialogState();
}

class _ProductPickerDialogState extends ConsumerState<_ProductPickerDialog> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _term = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(_ProductPickerDialog.debounce, () => _apply(value));
  }

  void _apply(String value) {
    _debounce?.cancel();
    if (mounted) setState(() => _term = value.trim());
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: (size.height - 32).clamp(240, 640),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Ürün seç',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Kapat',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _controller,
                autofocus: true,
                onChanged: _onChanged,
                onSubmitted: _apply,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  isDense: true,
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Ürün adı, marka veya barkod',
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(child: _results()),
          ],
        ),
      ),
    );
  }

  Widget _results() {
    if (_term.isEmpty) {
      return const StatusView(
        icon: Icons.search_rounded,
        title: 'Ürün arayın',
        message: 'Fiyat girmek istediğiniz ürünü adı, markası veya '
            'barkoduyla bulun.',
      );
    }
    final results = ref.watch(productOptionSearchProvider(_term));
    return results.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => StatusView(
        icon: Icons.cloud_off_rounded,
        title: 'Ürünler yüklenemedi',
        message: apiErrorMessage(error),
        actionLabel: 'Tekrar dene',
        onAction: () => ref.invalidate(productOptionSearchProvider(_term)),
      ),
      data: (products) {
        if (products.isEmpty) {
          return const StatusView(
            icon: Icons.inventory_2_outlined,
            title: 'Ürün bulunamadı',
            message: 'Farklı bir kelime deneyin.',
          );
        }
        return ListView.separated(
          itemCount: products.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final p = products[index];
            return ListTile(
              key: ValueKey(p.id),
              title: Text(p.name),
              subtitle: Text('${p.brandName} · ${p.barcode}'),
              trailing: Text(formatKurusExVat(p.basePriceKurus)),
              onTap: () => Navigator.pop(context, p),
            );
          },
        );
      },
    );
  }
}
