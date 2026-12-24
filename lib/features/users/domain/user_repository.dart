import '../../../core/paging/paged_result.dart';
import 'managed_user.dart';

/// Kullanici yonetimi (yalnizca admin; digerlerine sunucu 403 doner).
/// Kullanici silinmez, pasif yapilir.
abstract interface class UserRepository {
  Future<PagedResult<ManagedUser>> getUsers(UserQuery query);

  Future<ManagedUser> getUser(int id);

  /// Kayitli e-posta 409. Yeni kullanici her zaman aktif acilir.
  Future<ManagedUser> createUser(
    UserDraft draft, {
    required String email,
    required String password,
  });

  /// E-posta degismez. [rowVersion] eskiyse 409. Admin kendini pasif yapamaz
  /// ve rolunu degistiremez (400).
  Future<ManagedUser> updateUser(
    int id,
    UserDraft draft, {
    required String rowVersion,
  });

  /// Kilidi de acar, kullanicinin acik oturumlarini kapatir.
  Future<void> resetPassword(int id, String newPassword);
}
