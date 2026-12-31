import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_error.dart';
import '../../../core/paging/paged_list_parts.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/status_view.dart';
import '../../auth/domain/user_role.dart';
import '../application/user_providers.dart';
import '../domain/managed_user.dart';

/// Yonetim: tum kullanicilar, rol ve durum filtresiyle. Yalnizca admin.
class UserListScreen extends StatelessWidget {
  const UserListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kullanıcılar')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/admin/users/new'),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Yeni kullanıcı'),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                      16, constraints.maxWidth >= 720 ? 20 : 12, 16, 8),
                  child: const _Filters(),
                ),
                const Expanded(child: _UserList()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Filters extends ConsumerWidget {
  const _Filters();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<UserRole?>(
            initialValue: ref.watch(userRoleFilterProvider),
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Rol',
              border: OutlineInputBorder(),
            ),
            items: [
              const DropdownMenuItem(value: null, child: Text('Hepsi')),
              for (final r in UserRole.values)
                DropdownMenuItem(
                  value: r,
                  child: Text(r.label, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) =>
                ref.read(userRoleFilterProvider.notifier).state = v,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: DropdownButtonFormField<bool?>(
            initialValue: ref.watch(userActiveFilterProvider),
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Durum',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: null, child: Text('Hepsi')),
              DropdownMenuItem(value: true, child: Text('Aktif')),
              DropdownMenuItem(value: false, child: Text('Pasif')),
            ],
            onChanged: (v) =>
                ref.read(userActiveFilterProvider.notifier).state = v,
          ),
        ),
      ],
    );
  }
}

class _UserList extends ConsumerWidget {
  const _UserList();

  static const _prefetchDistance = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(usersProvider);
    return state.when(
      skipLoadingOnReload: true,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => StatusView(
        icon: Icons.cloud_off_rounded,
        title: 'Kullanıcılar yüklenemedi',
        message: apiErrorMessage(error),
        actionLabel: 'Tekrar dene',
        onAction: () => ref.invalidate(usersProvider),
      ),
      data: (data) {
        if (data.items.isEmpty) {
          return const StatusView(
            icon: Icons.people_outline,
            title: 'Kullanıcı bulunamadı',
            message: 'Filtreleri değiştirin.',
          );
        }
        final notifier = ref.read(usersProvider.notifier);
        return Column(
          children: [
            if (state.isLoading) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: ListView.separated(
                // FAB son satiri ortmesin.
                padding: const EdgeInsets.only(bottom: 88),
                itemCount: data.items.length + 1,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  if (index == data.items.length) {
                    return LoadMoreFooter(
                      state: data,
                      errorLabel: 'Diğer kullanıcılar yüklenemedi.',
                      onRetry: notifier.loadMore,
                    );
                  }
                  if (data.hasMore &&
                      data.loadMoreError == null &&
                      index >= data.items.length - _prefetchDistance) {
                    // Build sirasinda durum degistirilmez.
                    Future.microtask(notifier.loadMore);
                  }
                  return _UserTile(user: data.items[index]);
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({required this.user});

  final ManagedUser user;

  @override
  Widget build(BuildContext context) {
    final status = !user.isActive
        ? 'Pasif'
        : user.isLockedOut
            ? 'Kilitli'
            : null;
    return ListTile(
      key: ValueKey(user.id),
      title: Text(user.fullName),
      subtitle: Text([
        user.email,
        [
          user.role.label,
          if (user.customer case final c?) c.name,
          if (user.canChangeOrderStatus) 'Sipariş durumu izni var',
        ].join(' · '),
      ].join('\n')),
      isThreeLine: true,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (status != null)
            Chip(
              label: Text(status),
              visualDensity: VisualDensity.compact,
              backgroundColor: AppColors.sunken,
            ),
          const Icon(Icons.chevron_right),
        ],
      ),
      onTap: () => context.go('/admin/users/${user.id}'),
    );
  }
}
