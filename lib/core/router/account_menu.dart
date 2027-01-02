import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/presentation/widgets/user_menu_button.dart';
import '../../features/offline/application/offline_sync.dart';
import '../../features/orders/application/pending_order_providers.dart';
import '../config/app_version.dart';
import '../formatting/istanbul_time.dart';

/// Kullanici menusu + cevrimdisi veri satiri + cikis uyarisi. Auth ozelligi
/// digerlerini bilmez (D-010); baglanti burada kurulur.
class AccountMenuButton extends ConsumerWidget {
  const AccountMenuButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(offlineSyncProvider);
    return UserMenuButton(
      items: [
        if (sync.supported)
          PopupMenuItem<void>(
            enabled: !sync.running,
            onTap: () => _syncNow(context, ref),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.download_for_offline_outlined),
              title: const Text('Çevrimdışı veriyi güncelle'),
              subtitle: Text(_status(sync)),
            ),
          ),
        PopupMenuItem<void>(
          onTap: () => context.push('/password'),
          child: const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.password_outlined),
            title: Text('Şifre değiştir'),
          ),
        ),
        PopupMenuItem<void>(
          onTap: () => context.push('/update'),
          child: const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.system_update_outlined),
            title: Text('Uygulama güncelle'),
            subtitle: Text('Sürüm $appVersionName'),
          ),
        ),
      ],
      onSignOut: () => _signOut(context, ref),
    );
  }

  static String _status(OfflineSyncState sync) {
    if (sync.running) return 'İndiriliyor…';
    final at = sync.syncedAt;
    final last =
        at == null ? 'Henüz indirilmedi' : 'Son: ${formatIstanbulDateTime(at)}';
    return sync.error == null ? last : '$last · son deneme başarısız';
  }

  Future<void> _syncNow(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final controller = ref.read(offlineSyncProvider.notifier);
    await controller.syncNow();
    if (!context.mounted) return;
    final failed = ref.read(offlineSyncProvider).error != null;
    messenger.showSnackBar(SnackBar(
      content: Text(failed
          ? 'Veriler indirilemedi. Bağlantınızı kontrol edip tekrar deneyin.'
          : 'Katalog ve fiyatlar cihaza indirildi.'),
    ));
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final auth = ref.read(authControllerProvider.notifier);
    // Kaydin kendisi okunur: izlenmeyen saglayici henuz yuklenmemis olabilir.
    final userId = ref.read(currentUserProvider)?.id;
    final store = ref.read(pendingOrderStoreProvider);
    final pending =
        store == null || userId == null ? 0 : (await store.list(userId)).length;
    if (pending > 0) {
      if (!context.mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Gönderilmemiş sipariş var'),
          content: Text('$pending sipariş henüz gönderilmedi. Çıkarsanız '
              'siparişler bu cihazda saklanır, ancak siz yeniden giriş yapana '
              'kadar gönderilmez.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Yine de çık'),
            ),
          ],
        ),
      );
      if (!(ok ?? false)) return;
    }
    await auth.signOut();
  }
}
