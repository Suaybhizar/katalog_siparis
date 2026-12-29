import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/excel/excel_download_button.dart';
import '../../../../core/excel/excel_transfer.dart';
import '../../../../core/theme/app_colors.dart';
import '../../application/customer_providers.dart';
import '../../domain/customer.dart';
import '../widgets/customer_list_view.dart';
import '../widgets/customer_search_field.dart';

/// Yonetim: tum musteriler (pasifler dahil). Yalnizca admin.
class CustomerAdminListScreen extends ConsumerWidget {
  const CustomerAdminListScreen({super.key});

  static const _scope = CustomerListScope.management;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Müşteriler'),
        actions: [
          // Kisisel veri: her indirme sunucuda denetim kaydina yazilir.
          ExcelDownloadButton.icon(
            fileName: 'musteriler.xlsx',
            download: () => ref.read(excelExporterProvider)('customers.xlsx'),
          ),
          IconButton(
            tooltip: 'Silinen müşteriler',
            icon: const Icon(Icons.person_off_outlined),
            onPressed: () => context.go('/admin/customers/deleted'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/admin/customers/new'),
        icon: const Icon(Icons.add),
        label: const Text('Yeni müşteri'),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 720;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, wide ? 20 : 12, 16, 8),
                    child: const CustomerSearchField(scope: _scope),
                  ),
                  Expanded(
                    child: CustomerListView(
                      scope: _scope,
                      itemBuilder: (context, customer) =>
                          _CustomerAdminTile(customer: customer),
                    ),
                  ),
                  // FAB son satiri ortmesin.
                  const SizedBox(height: 72),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CustomerAdminTile extends StatelessWidget {
  const _CustomerAdminTile({required this.customer});

  final Customer customer;

  @override
  Widget build(BuildContext context) {
    final details = [
      customer.code,
      if (customer.city != null) customer.city!,
      customer.priceListName != null
          ? '${customer.priceListName} fiyat listesi'
          : 'Genel fiyat',
    ];
    return ListTile(
      key: ValueKey(customer.id),
      leading: CircleAvatar(child: Text(customer.name.characters.first)),
      title: Text(customer.name),
      subtitle: Text(details.join(' · ')),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!customer.isActive)
            const Chip(
              label: Text('Pasif'),
              visualDensity: VisualDensity.compact,
              backgroundColor: AppColors.sunken,
            ),
          const Icon(Icons.chevron_right),
        ],
      ),
      onTap: () => context.go('/admin/customers/${customer.id}'),
    );
  }
}
