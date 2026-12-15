import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../application/customer_providers.dart';
import '../domain/customer.dart';

/// Musteri secimi. Secilen musteri katalog fiyatlarini ve sepeti belirler.
class CustomerSelectScreen extends ConsumerWidget {
  const CustomerSelectScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customers = ref.watch(filteredCustomersProvider);
    final selected = ref.watch(selectedCustomerProvider);

    void select(Customer? customer) {
      ref.read(selectedCustomerProvider.notifier).state = customer;
      ref.read(customerSearchQueryProvider.notifier).state = '';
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
      // Genis ekranda liste cok uzamasin diye ortalanir.
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  autofocus: true,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Müşteri adı, şehir veya vergi no ara',
                  ),
                  onChanged: (value) => ref
                      .read(customerSearchQueryProvider.notifier)
                      .state = value,
                ),
              ),
              Expanded(
                child: customers.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, _) =>
                      Center(child: Text('Müşteriler yüklenemedi: $error')),
                  data: (list) {
                    if (list.isEmpty) {
                      return const Center(child: Text('Müşteri bulunamadı'));
                    }
                    return ListView.separated(
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final customer = list[index];
                        final isSelected = customer.id == selected?.id;
                        return ListTile(
                          selected: isSelected,
                          leading: CircleAvatar(
                            child: Text(customer.name.characters.first),
                          ),
                          title: Text(customer.name),
                          subtitle: Text([
                            customer.city,
                            if (customer.priceListName != null)
                              '${customer.priceListName} fiyat listesi',
                          ].join(' · ')),
                          trailing: isSelected
                              ? const Icon(Icons.check_circle)
                              : const Icon(Icons.chevron_right),
                          onTap: () => select(customer),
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
