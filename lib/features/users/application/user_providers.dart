import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/network/api_client.dart';
import '../../../core/paging/paged_controller.dart';
import '../../../core/paging/paged_result.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/domain/user_role.dart';
import '../../customers/application/customer_admin_providers.dart';
import '../data/api_user_repository.dart';
import '../data/fake_user_repository.dart';
import '../domain/managed_user.dart';
import '../domain/user_repository.dart';

/// Kullanici yonetimi (yalnizca admin). Arayuzdeki rol kontrolu gorunum
/// icindir; sunucu admin olmayana 403 doner.
final userRepositoryProvider = Provider<UserRepository>((ref) {
  if (Env.useFakeApi) {
    return FakeUserRepository(
        currentUserId: () => ref.read(currentUserProvider)?.id);
  }
  return ApiUserRepository(ref.watch(dioProvider));
});

final userRoleFilterProvider =
    StateProvider.autoDispose<UserRole?>((ref) => null);

/// null: aktif ve pasif birlikte.
final userActiveFilterProvider =
    StateProvider.autoDispose<bool?>((ref) => null);

class UsersController extends PagedListController<ManagedUser> {
  @override
  void watchInputs() {
    ref.watch(userRepositoryProvider);
    ref.watch(userRoleFilterProvider);
    ref.watch(userActiveFilterProvider);
  }

  @override
  Future<PagedResult<ManagedUser>> load(int page) =>
      ref.read(userRepositoryProvider).getUsers(UserQuery(
            role: ref.read(userRoleFilterProvider),
            isActive: ref.read(userActiveFilterProvider),
            page: page,
          ));

  @override
  Object keyOf(ManagedUser item) => item.id;
}

final usersProvider =
    AsyncNotifierProvider.autoDispose<UsersController, PagedState<ManagedUser>>(
        UsersController.new);

final managedUserProvider =
    FutureProvider.autoDispose.family<ManagedUser, int>((ref, id) {
  return ref.watch(userRepositoryProvider).getUser(id);
});

/// Ekleme, guncelleme ve sifre sifirlama. Hatalar cagirana iletilir.
class UserActions {
  UserActions(this._ref);

  final Ref _ref;

  UserRepository get _repository => _ref.read(userRepositoryProvider);

  Future<void> create(
    UserDraft draft, {
    required String email,
    required String password,
  }) async {
    await _repository.createUser(draft, email: email, password: password);
    _refreshLists();
  }

  Future<void> update(ManagedUser existing, UserDraft draft) async {
    await _repository.updateUser(existing.id, draft,
        rowVersion: existing.rowVersion);
    _refreshLists();
    _ref.invalidate(managedUserProvider(existing.id));
  }

  /// Acik form kaydedilmemis degisikliklerini korusun diye ayrinti
  /// tazelenmez; surumu form kendisi alir.
  Future<void> resetPassword(int id, String newPassword) async {
    await _repository.resetPassword(id, newPassword);
    _refreshLists();
  }

  void _refreshLists() {
    _ref.invalidate(usersProvider);
    // Musteri formundaki temsilci secici.
    _ref.invalidate(salesRepOptionsProvider);
  }
}

final userActionsProvider = Provider<UserActions>(UserActions.new);
