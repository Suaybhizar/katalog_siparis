import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/status_view.dart';
import '../application/auth_controller.dart';

/// Acilista onceki oturum okunurken gosterilir (kisa surer). Web'de sunucuya
/// ulasilamazsa giris ekrani yerine yeniden deneme sunar: oturum duruyor
/// olabilir.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    return Scaffold(
      body: auth.hasError && !auth.isLoading
          ? StatusView(
              icon: Icons.cloud_off_rounded,
              title: 'Oturum açılamadı',
              message: 'Bağlantınızı kontrol edip tekrar deneyin.',
              actionLabel: 'Tekrar dene',
              onAction: () => ref.invalidate(authControllerProvider),
            )
          : const Center(
              child: CircularProgressIndicator(semanticsLabel: 'Yükleniyor'),
            ),
    );
  }
}
