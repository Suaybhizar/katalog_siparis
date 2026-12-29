import '../../../core/paging/paged_result.dart';

/// Silinmiş müşteri: anonimleştirme listesi için özet (D-053).
class DeletedCustomer {
  const DeletedCustomer({
    required this.id,
    required this.code,
    required this.name,
    this.city,
    this.deletedAt,
    this.anonymizedAt,
    required this.rowVersion,
  });

  final String id;
  final String code;
  final String name;
  final String? city;
  final DateTime? deletedAt;

  /// Doluysa kişisel veriler kalıcı olarak silinmiştir.
  final DateTime? anonymizedAt;
  final String rowVersion;

  bool get isAnonymized => anonymizedAt != null;
}

/// Yalnızca admin; internet ister, cihaza kaydedilmez.
abstract interface class DeletedCustomerRepository {
  Future<PagedResult<DeletedCustomer>> getDeletedCustomers({
    String search = '',
    int page = 1,
  });

  /// Kişisel verileri geri alınamaz biçimde siler. Kayıt arada değiştiyse,
  /// geri getirildiyse veya zaten anonimse 409.
  Future<void> anonymizeCustomer(String id, {required String rowVersion});
}
