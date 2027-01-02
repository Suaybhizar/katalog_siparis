import '../../../core/network/fake_problem.dart';
import '../../../core/text/password_rules.dart';
import '../../../core/paging/paged_result.dart';
import '../../auth/domain/user_role.dart';
import '../domain/managed_user.dart';
import '../domain/user_repository.dart';

/// Ornek verilerle kullanici yonetimi (USE_FAKE_API=true). Sunucunun
/// kurallarini taklit eder. Buradan eklenen kullanici sahte modda giris
/// yapamaz (giris yalnizca demo kullanicilarla).
class FakeUserRepository implements UserRepository {
  FakeUserRepository({int? Function()? currentUserId})
      : _currentUserId = currentUserId ?? (() => 1);

  final int? Function() _currentUserId;

  final List<ManagedUser> users = [
    const ManagedUser(
      id: 1,
      email: 'admin@katalog.local',
      fullName: 'Sistem Yöneticisi',
      role: UserRole.admin,
      isActive: true,
      rowVersion: '1',
    ),
    const ManagedUser(
      id: 2,
      email: 'personel@katalog.local',
      fullName: 'Örnek Personel',
      role: UserRole.staff,
      isActive: true,
      rowVersion: '1',
    ),
    const ManagedUser(
      id: 3,
      email: 'satis@katalog.local',
      fullName: 'Örnek Satış Temsilcisi',
      role: UserRole.salesRep,
      isActive: true,
      rowVersion: '1',
    ),
    const ManagedUser(
      id: 4,
      email: 'bayi@katalog.local',
      fullName: 'Örnek Bayi',
      role: UserRole.dealer,
      customer: UserCustomer(id: 'C001', name: 'Güzellik Dünyası Kozmetik'),
      isActive: true,
      rowVersion: '1',
    ),
  ];

  @override
  Future<PagedResult<ManagedUser>> getUsers(UserQuery query) async {
    final matches = users
        .where((u) =>
            (query.role == null || u.role == query.role) &&
            (query.isActive == null || u.isActive == query.isActive))
        .toList();
    return PagedResult(
      items: matches
          .skip((query.page - 1) * query.pageSize)
          .take(query.pageSize)
          .toList(),
      page: query.page,
      pageSize: query.pageSize,
      totalCount: matches.length,
    );
  }

  @override
  Future<ManagedUser> getUser(int id) async => users[_index(id)];

  @override
  Future<ManagedUser> createUser(
    UserDraft draft, {
    required String email,
    required String password,
  }) async {
    _validate(draft, {
      'Email': UserRules.email(email),
      'Password': PasswordRules.validate(password),
    });
    final normalized = email.trim().toLowerCase();
    if (users.any((u) => u.email == normalized)) {
      throw fakeProblem(409, 'Bu e-postayla kayıtlı bir kullanıcı zaten var.');
    }
    final user = ManagedUser(
      id: users.length + 1,
      email: normalized,
      fullName: draft.fullName.trim(),
      role: draft.role,
      customer: draft.customer,
      isActive: true,
      orderPermission: _permission(draft, null),
      rowVersion: '1',
    );
    users.add(user);
    return user;
  }

  @override
  Future<ManagedUser> updateUser(
    int id,
    UserDraft draft, {
    required String rowVersion,
  }) async {
    final index = _index(id);
    final current = users[index];
    _validate(draft, {
      if (id == _currentUserId() &&
          (!draft.isActive || draft.role != current.role))
        'IsActive':
            'Kendi hesabınızı pasif yapamaz veya rolünüzü değiştiremezsiniz.',
    });
    if (current.rowVersion != rowVersion) {
      throw fakeProblem(
          409, 'Kayıt başka bir işlemle değişti, lütfen tekrar deneyin.');
    }
    return users[index] = ManagedUser(
      id: id,
      email: current.email,
      fullName: draft.fullName.trim(),
      role: draft.role,
      customer: draft.customer,
      isActive: draft.isActive,
      isLockedOut: current.isLockedOut,
      orderPermission: _permission(draft, current),
      rowVersion: _next(rowVersion),
    );
  }

  @override
  Future<void> resetPassword(int id, String newPassword) async {
    final index = _index(id);
    final error = PasswordRules.validate(newPassword);
    if (error != null) throw _invalid({'NewPassword': error});
    final u = users[index];
    users[index] = ManagedUser(
      id: u.id,
      email: u.email,
      fullName: u.fullName,
      role: u.role,
      customer: u.customer,
      isActive: u.isActive,
      orderPermission: u.orderPermission,
      rowVersion: _next(u.rowVersion),
    );
  }

  /// Zaten varsa ilk veren korunur; rol degisirse yeni izin sayilir.
  OrderPermission? _permission(UserDraft draft, ManagedUser? current) {
    if (!draft.canChangeOrderStatus) return null;
    final kept = current?.role == draft.role ? current?.orderPermission : null;
    if (kept != null) return kept;
    final admin = users.where((u) => u.id == _currentUserId()).firstOrNull;
    return OrderPermission(
      grantedByName: admin?.fullName ?? 'Sistem Yöneticisi',
      grantedAt: DateTime.now().toUtc(),
    );
  }

  int _index(int id) {
    final index = users.indexWhere((u) => u.id == id);
    return index >= 0 ? index : throw fakeProblem(404, 'Kullanıcı bulunamadı.');
  }

  void _validate(UserDraft d, Map<String, String?> extra) {
    final errors = {
      ...extra,
      'FullName': UserRules.fullName(d.fullName),
      if (d.role.isDealer && d.customer == null)
        'CustomerId': UserRules.customerRequiredMessage,
      if (!d.role.isDealer && d.customer != null)
        'CustomerId': 'Yalnızca bayi kullanıcıları bir müşteriye bağlanır.',
      if (d.canChangeOrderStatus && !d.role.canHoldOrderPermission)
        'CanChangeOrderStatus':
            'Sipariş durumu izni yalnızca Personel ve Satış Temsilcisine verilir.',
    }..removeWhere((_, v) => v == null);
    if (errors.isNotEmpty) throw _invalid(errors);
  }

  static String _next(String version) => '${int.parse(version) + 1}';

  static Exception _invalid(Map<String, String?> errors) =>
      fakeProblem(400, 'Girilen bilgiler geçersiz.', errors: {
        for (final e in errors.entries) e.key: [e.value],
      });
}
