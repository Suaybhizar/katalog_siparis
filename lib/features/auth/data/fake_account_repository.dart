import '../../../core/network/fake_problem.dart';
import '../../../core/text/password_rules.dart';
import '../domain/account_repository.dart';
import 'fake_auth_repository.dart';

/// Ornek veri: mevcut sifre denetlenir ama demo sifresi degismez.
class FakeAccountRepository implements AccountRepository {
  const FakeAccountRepository();

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final errors = {
      if (currentPassword != FakeAuthRepository.demoPassword)
        'CurrentPassword': ['Mevcut şifre hatalı.'],
      if (PasswordRules.validate(newPassword) case final error?)
        'NewPassword': [error],
    };
    if (errors.isNotEmpty) {
      throw fakeProblem(400, 'Gönderilen bilgiler geçersiz.', errors: errors);
    }
  }
}
