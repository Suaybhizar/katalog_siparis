import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../application/customer_providers.dart';

/// Baslik cubugunda secili musteri; dokununca musteri secimi acilir.
class SelectedCustomerButton extends ConsumerWidget {
  const SelectedCustomerButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customer = ref.watch(selectedCustomerProvider);
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final label = customer?.name ?? 'Müşteri seç';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ActionChip(
        avatar: Icon(
          customer == null ? Icons.person_add_alt : Icons.storefront,
          size: 18,
        ),
        label: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: narrow ? 110 : 240),
          child: Text(label, overflow: TextOverflow.ellipsis),
        ),
        tooltip: customer == null ? 'Müşteri seç' : 'Müşteriyi değiştir',
        onPressed: () => context.push('/customers'),
      ),
    );
  }
}
