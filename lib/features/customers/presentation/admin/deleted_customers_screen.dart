import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/formatting/istanbul_time.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/paging/paged_list_parts.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/status_view.dart';
import '../../application/deleted_customer_providers.dart';
import '../../domain/deleted_customer.dart';

/// Yönetim: silinmiş müşteriler ve KVKK anonimleştirmesi. Yalnızca admin.
class DeletedCustomersScreen extends ConsumerWidget {
  const DeletedCustomersScreen({super.key});

  /// Son satıra bu kadar kala sonraki sayfa istenir.
  static const prefetchDistance = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(deletedCustomersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Silinen müşteriler')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: PagedSearchField(
                  provider: deletedCustomerSearchProvider,
                  hint: 'Kod veya unvan ara',
                ),
              ),
              if (state.isLoading && state.hasValue)
                const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: state.when(
                  skipLoadingOnReload: true,
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, _) => StatusView(
                    icon: Icons.cloud_off_rounded,
                    title: 'Silinen müşteriler yüklenemedi',
                    message: apiErrorMessage(error),
                    actionLabel: 'Tekrar dene',
                    onAction: () => ref.invalidate(deletedCustomersProvider),
                  ),
                  data: (data) {
                    if (data.items.isEmpty) {
                      final searching = ref
                          .watch(deletedCustomerSearchProvider)
                          .trim()
                          .isNotEmpty;
                      return StatusView(
                        icon: Icons.person_off_outlined,
                        title: searching
                            ? 'Müşteri bulunamadı'
                            : 'Silinen müşteri yok',
                      );
                    }
                    final notifier =
                        ref.read(deletedCustomersProvider.notifier);
                    return ListView.separated(
                      itemCount: data.items.length + 1,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        if (index == data.items.length) {
                          return LoadMoreFooter(
                            state: data,
                            errorLabel: 'Diğer müşteriler yüklenemedi.',
                            onRetry: notifier.loadMore,
                          );
                        }
                        if (data.hasMore &&
                            data.loadMoreError == null &&
                            index >= data.items.length - prefetchDistance) {
                          // Build sırasında durum değiştirilmez.
                          Future.microtask(notifier.loadMore);
                        }
                        final customer = data.items[index];
                        return _DeletedCustomerTile(
                          key: ValueKey(customer.id),
                          customer: customer,
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeletedCustomerTile extends ConsumerStatefulWidget {
  const _DeletedCustomerTile({super.key, required this.customer});

  final DeletedCustomer customer;

  @override
  ConsumerState<_DeletedCustomerTile> createState() =>
      _DeletedCustomerTileState();
}

class _DeletedCustomerTileState extends ConsumerState<_DeletedCustomerTile> {
  bool _busy = false;

  Future<void> _anonymize() async {
    if (_busy) return;
    final customer = widget.customer;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Müşteri anonimleştirilsin mi?'),
        content: Text(
          '${customer.name} (${customer.code})\n\n'
          'Unvan, vergi, telefon, e-posta ve adres bilgileri ile bağlı bayi '
          'kullanıcısının adı ve e-postası kalıcı olarak silinir. '
          'Bu işlem geri alınamaz.\n\n'
          'Siparişler ve tutarları kalır. Sipariş notlarına yazılmış kişisel '
          'bilgiler ve eski yedekler silinmez.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Anonimleştir'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    String message;
    try {
      await ref.read(deletedCustomerRepositoryProvider).anonymizeCustomer(
            customer.id,
            rowVersion: customer.rowVersion,
          );
      message = 'Müşteri anonimleştirildi.';
    } catch (error) {
      message = apiErrorMessage(error);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    messenger.showSnackBar(SnackBar(content: Text(message)));
    // Hatada da: 409 ise kayıt başka yerde değişmiştir.
    ref.invalidate(deletedCustomersProvider);
  }

  @override
  Widget build(BuildContext context) {
    final customer = widget.customer;
    final deletedAt = customer.deletedAt;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      // Büyük yazıda düğme alt satıra iner.
      child: Wrap(
        spacing: 16,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(customer.name,
                  style: Theme.of(context).textTheme.titleSmall),
              Text(
                [
                  customer.code,
                  if (customer.city != null) customer.city!,
                  if (deletedAt != null)
                    'Silindi: ${formatIstanbulDate(deletedAt)}',
                ].join(' · '),
                style: const TextStyle(color: AppColors.inkMuted),
              ),
            ],
          ),
          if (customer.isAnonymized)
            const Chip(
              label: Text('Anonim'),
              visualDensity: VisualDensity.compact,
              backgroundColor: AppColors.sunken,
            )
          else
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: AppColors.error,
              ),
              onPressed: _busy ? null : _anonymize,
              child: const Text('Anonimleştir'),
            ),
        ],
      ),
    );
  }
}
