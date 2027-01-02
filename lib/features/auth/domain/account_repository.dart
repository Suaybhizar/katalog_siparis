/// Oturumdaki kullanicinin kendi hesabi.
abstract interface class AccountRepository {
  /// Basarida kullanicinin diger oturumlari kapanir, bu oturum acik kalir.
  /// Hatali alanlar 400 ile doner: `currentPassword`, `newPassword`.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });
}
