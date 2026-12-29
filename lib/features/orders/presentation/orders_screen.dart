import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/excel/excel_download_button.dart';
import '../../../core/excel/excel_transfer.dart';
import '../../../core/formatting/istanbul_time.dart';
import '../../../core/formatting/price_format.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/status_view.dart';
import '../../auth/application/auth_controller.dart' show clockProvider;
import '../application/order_providers.dart';
import '../domain/order_status.dart';
import 'date_text.dart';
import 'widgets/order_status_chip.dart';
import 'widgets/pending_orders_tile.dart';

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(ordersProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Siparişler'),
        actions: [
          ExcelDownloadButton.icon(
            fileName: 'siparisler.xlsx',
            download: () => _downloadOrders(context, ref),
          ),
          // Web'de fareyle asagi cekip yenilemek zor; bos listede de gerekir.
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh_rounded),
            onPressed:
                orders.isLoading ? null : () => ref.invalidate(ordersProvider),
          ),
        ],
      ),
      body: Column(children: [
        const PendingOrdersTile(),
        const _StatusFilter(),
        Expanded(
            child: orders.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => StatusView(
            icon: Icons.cloud_off_rounded,
            title: 'Siparişler yüklenemedi',
            message: apiErrorMessage(error),
            actionLabel: 'Tekrar dene',
            onAction: () => ref.invalidate(ordersProvider),
          ),
          data: (state) {
            final list = state.items;
            if (list.isEmpty && ref.watch(orderStatusFilterProvider) != null) {
              return StatusView(
                icon: Icons.filter_alt_off_outlined,
                title: 'Bu durumda sipariş yok',
                actionLabel: 'Tümünü göster',
                onAction: () =>
                    ref.read(orderStatusFilterProvider.notifier).state = null,
              );
            }
            if (list.isEmpty) {
              return StatusView(
                icon: Icons.receipt_long_outlined,
                title: 'Henüz sipariş yok',
                message: 'Sepetten gönderdiğiniz siparişler burada listelenir.',
                actionLabel: 'Kataloğa git',
                onAction: () => context.go('/'),
              );
            }
            final footer = state.loadingMore || state.loadMoreError != null;
            return RefreshIndicator(
              onRefresh: () => ref.read(ordersProvider.notifier).refresh(),
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (n.metrics.extentAfter < 400) {
                    ref.read(ordersProvider.notifier).loadMore();
                  }
                  return false;
                },
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 900),
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: list.length + (footer ? 1 : 0),
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        if (index >= list.length) {
                          return _Footer(state: state);
                        }
                        final order = list[index];
                        return ListTile(
                          minVerticalPadding: 12,
                          title:
                              Text('${order.number} · ${order.customerName}'),
                          subtitle: Text(
                            '${formatDateTime(order.createdAt)} · '
                            '${order.totalQuantity} adet',
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(formatKurus(order.grandTotalKurus)),
                              const SizedBox(height: 4),
                              OrderStatusChip(status: order.status),
                            ],
                          ),
                          onTap: () => context.go('/orders/${order.id}'),
                        );
                      },
                    ),
                  ),
                ),
              ),
            );
          },
        )),
      ]),
    );
  }
}

/// Secilen tarih araligindaki siparisler, ekrandaki durum filtresiyle.
/// Araligin ust siniri (366 gun) sunucuda denetlenir.
Future<Uint8List?> _downloadOrders(BuildContext context, WidgetRef ref) async {
  final day = istanbulDateOf(ref.read(clockProvider)());
  final today = DateTime(day.year, day.month, day.day);
  final range = await showDateRangePicker(
    context: context,
    initialDateRange: DateTimeRange(
      start: DateTime(today.year, today.month, today.day - 29),
      end: today,
    ),
    firstDate: DateTime(today.year - 5),
    lastDate: today,
    helpText: 'İndirilecek siparişlerin tarihi',
    saveText: 'İndir',
    cancelText: 'Vazgeç',
  );
  if (range == null || !context.mounted) return null;
  final status = ref.read(orderStatusFilterProvider);
  return ref.read(excelExporterProvider)('orders.xlsx', query: {
    'from': formatApiDate(range.start),
    'to': formatApiDate(range.end),
    if (status != null) 'status': status.apiName,
  });
}

/// Durum filtresi; dar ekranda yana kayar. Taslak yok: siparis sunucuda
/// dogrudan Gonderildi olur (D-040).
class _StatusFilter extends ConsumerWidget {
  const _StatusFilter();

  static const _options = [
    (null, 'Tümü'),
    (OrderStatus.submitted, 'Onay bekleyen'),
    (OrderStatus.approved, 'Onaylanan'),
    (OrderStatus.preparing, 'Hazırlanan'),
    (OrderStatus.shipped, 'Sevk edilen'),
    (OrderStatus.delivered, 'Teslim edilen'),
    (OrderStatus.cancelled, 'İptal edilen'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(orderStatusFilterProvider);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.lg, vertical: AppSpace.sm),
      child: Row(
        children: [
          for (final (status, label) in _options)
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.sm),
              child: ChoiceChip(
                label: Text(label),
                selected: status == selected,
                onSelected: (_) =>
                    ref.read(orderStatusFilterProvider.notifier).state = status,
              ),
            ),
        ],
      ),
    );
  }
}

class _Footer extends ConsumerWidget {
  const _Footer({required this.state});

  final OrdersState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (state.loadMoreError != null) {
      return Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(
          children: [
            Text(
              'Diğer siparişler yüklenemedi. '
              '${apiErrorMessage(state.loadMoreError!)}',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpace.sm),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Tekrar dene'),
              onPressed: () => ref.read(ordersProvider.notifier).loadMore(),
            ),
          ],
        ),
      );
    }
    return const Padding(
      padding: EdgeInsets.all(AppSpace.lg),
      child: Center(
        child: SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      ),
    );
  }
}
