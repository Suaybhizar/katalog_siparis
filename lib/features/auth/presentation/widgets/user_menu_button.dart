import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../application/auth_controller.dart';

/// Baslik cubugunda kullanici menusu: ad, rol ve "Cikis yap".
class UserMenuButton extends ConsumerWidget {
  const UserMenuButton({super.key, this.items = const [], this.onSignOut});

  /// "Cikis yap"tan once gosterilecek ek satirlar.
  final List<PopupMenuEntry<void>> items;

  /// Verilmezse dogrudan cikis yapilir.
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) return const SizedBox.shrink();
    final initial =
        user.fullName.isEmpty ? '?' : user.fullName.characters.first;

    return PopupMenuButton<void>(
      tooltip: 'Hesap',
      position: PopupMenuPosition.under,
      icon: CircleAvatar(
        radius: 16,
        backgroundColor: AppColors.plumSoft,
        foregroundColor: AppColors.plum,
        child: Text(initial),
      ),
      itemBuilder: (context) => [
        PopupMenuItem<void>(
          enabled: false,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(user.fullName,
                style: const TextStyle(color: AppColors.ink)),
            subtitle: Text('${user.role.label} · ${user.email}'),
          ),
        ),
        const PopupMenuDivider(),
        ...items,
        PopupMenuItem<void>(
          onTap: onSignOut ??
              () => ref.read(authControllerProvider.notifier).signOut(),
          child: const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.logout),
            title: Text('Çıkış yap'),
          ),
        ),
      ],
    );
  }
}
