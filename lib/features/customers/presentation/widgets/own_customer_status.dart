import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../application/customer_providers.dart';

/// Bayinin musteri kaydi henuz yokken gosterilir: yukleniyor veya
/// "alinamadi, tekrar dene". Bayi musteri secemedigi icin tek yol budur.
class OwnCustomerStatus extends ConsumerWidget {
  const OwnCustomerStatus({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final own = ref.watch(ownCustomerProvider);
    if (own.isLoading) {
      return const Padding(
        padding: EdgeInsets.all(AppSpace.md),
        child: LinearProgressIndicator(),
      );
    }
    return Row(
      children: [
        const Expanded(child: Text('Müşteri kaydınız alınamadı.')),
        TextButton(
          onPressed: () => ref.read(ownCustomerProvider.notifier).load(),
          child: const Text('Tekrar dene'),
        ),
      ],
    );
  }
}
