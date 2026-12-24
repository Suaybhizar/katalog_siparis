import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/widgets/status_view.dart';
import '../../application/customer_providers.dart';
import '../../domain/customer.dart';
import '../../domain/customer_query.dart';

/// Aktif bir musteri sectirir (sunucuda arama); vazgecilirse null.
Future<Customer?> showCustomerPicker(BuildContext context) =>
    showDialog<Customer>(
      context: context,
      builder: (_) => const _CustomerPickerDialog(),
    );

final _customerOptionsProvider = FutureProvider.autoDispose
    .family<CustomerPage, String>((ref, term) => ref
        .watch(customerRepositoryProvider)
        .getCustomers(CustomerQuery(search: term, activeOnly: true)));

class _CustomerPickerDialog extends ConsumerStatefulWidget {
  const _CustomerPickerDialog();

  static const debounce = Duration(milliseconds: 300);

  @override
  ConsumerState<_CustomerPickerDialog> createState() =>
      _CustomerPickerDialogState();
}

class _CustomerPickerDialogState extends ConsumerState<_CustomerPickerDialog> {
  Timer? _debounce;
  String _term = '';

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(_CustomerPickerDialog.debounce, () => _apply(value));
  }

  void _apply(String value) {
    _debounce?.cancel();
    if (mounted) setState(() => _term = value.trim());
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: (height - 32).clamp(240, 640),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Müşteri seç',
                        style: Theme.of(context).textTheme.titleLarge),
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
                autofocus: true,
                onChanged: _onChanged,
                onSubmitted: _apply,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  isDense: true,
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Unvan, kod veya şehir',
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
    final provider = _customerOptionsProvider(_term);
    return ref.watch(provider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => StatusView(
            icon: Icons.cloud_off_rounded,
            title: 'Müşteriler yüklenemedi',
            message: apiErrorMessage(error),
            actionLabel: 'Tekrar dene',
            onAction: () => ref.invalidate(provider),
          ),
          data: (page) {
            if (page.items.isEmpty) {
              return const StatusView(
                icon: Icons.storefront_outlined,
                title: 'Müşteri bulunamadı',
                message: 'Farklı bir kelime deneyin. Pasif müşteriler '
                    'listelenmez.',
              );
            }
            return ListView.separated(
              itemCount: page.items.length + 1,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                if (index == page.items.length) {
                  return page.hasMore
                      ? const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('Daha fazla müşteri var; aramayı '
                              'daraltın.'),
                        )
                      : const SizedBox.shrink();
                }
                final c = page.items[index];
                return ListTile(
                  key: ValueKey(c.id),
                  title: Text(c.name),
                  subtitle:
                      Text([c.code, if (c.city != null) c.city!].join(' · ')),
                  onTap: () => Navigator.pop(context, c),
                );
              },
            );
          },
        );
  }
}
