import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../application/customer_providers.dart';
import '../domain/customer.dart';
import 'widgets/customer_list_view.dart';
import 'widgets/customer_search_field.dart';

/// Musteri secimi. Secilen musteri katalog fiyatlarini ve sepeti belirler.
/// Liste sunucudan sayfali gelir; kullanici yalnizca gorebildigi musterileri
/// gorur (temsilci: atanmislar). Yalnizca aktif musteriler secilebilir.
class CustomerSelectScreen extends ConsumerWidget {
  const CustomerSelectScreen({super.key});

  static const _scope = CustomerListScope.selection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedCustomerProvider);

    void select(Customer? customer) {
      ref.read(selectedCustomerProvider.notifier).state = customer;
      ref.read(customerSearchQueryProvider(_scope).notifier).state = '';
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/');
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Müşteri Seç'),
        actions: [
          if (selected != null)
            TextButton(
              onPressed: () => select(null),
              child: const Text('Seçimi kaldır'),
            ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          // Genis ekranda liste cok uzamasin diye ortalanir.
          final wide = constraints.maxWidth >= 720;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, wide ? 20 : 12, 16, 8),
                    child: const CustomerSearchField(
                      scope: _scope,
                      autofocus: true,
                    ),
                  ),
                  Expanded(
                    child: CustomerListView(
                      scope: _scope,
                      itemBuilder: (context, customer) => _CustomerTile(
                        customer: customer,
                        selected: customer.id == selected?.id,
                        onTap: () => select(customer),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CustomerTile extends StatelessWidget {
  const _CustomerTile({
    required this.customer,
    required this.selected,
    required this.onTap,
  });

  final Customer customer;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final details = [
      customer.code,
      if (customer.city != null) customer.city!,
      if (customer.priceListName != null)
        '${customer.priceListName} fiyat listesi',
    ];
    return ListTile(
      key: ValueKey(customer.id),
      selected: selected,
      leading: CircleAvatar(child: Text(customer.name.characters.first)),
      title: Text(customer.name),
      subtitle: Text(details.join(' · ')),
      trailing: selected
          ? const Icon(Icons.check_circle)
          : const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
