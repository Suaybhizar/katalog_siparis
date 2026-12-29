import '../../../core/network/fake_problem.dart';
import '../../../core/paging/paged_result.dart';
import '../../../core/text/turkish_text.dart';
import '../domain/customer.dart';
import '../domain/customer_detail.dart';
import '../domain/customer_query.dart';
import '../domain/customer_repository.dart';
import '../domain/deleted_customer.dart';

/// Ornek musterilerle bellekte calisir (USE_FAKE_API=true ve testler).
/// Musteri fiyatlari ornek katalogda (FakeCatalogData); fiyat sunucuda
/// cozulur (D-032). Arama, sayfalama ve hatalar sunucudakiyle ayni
/// kurallarla: hatalar API gibi ProblemDetails govdeli DioException olur.
class FakeCustomerRepository
    implements CustomerRepository, DeletedCustomerRepository {
  FakeCustomerRepository({
    List<FakeCustomer>? customers,
    this.priceLists = samplePriceLists,
    this.salesReps = sampleSalesReps,
    List<DeletedCustomer> deleted = const [],
  })  : _customers = [...(customers ?? sampleCustomers)],
        _deleted = [...deleted];

  final List<FakeCustomer> _customers;
  final List<DeletedCustomer> _deleted;
  final List<LookupOption> priceLists;
  final List<LookupOption> salesReps;

  int _nextId = 1;

  static const samplePriceLists = [
    LookupOption(id: 1, name: 'Genel Liste', note: 'Varsayılan'),
    LookupOption(id: 2, name: 'Bayi'),
  ];

  static const sampleSalesReps = [
    LookupOption(id: 7, name: 'Selin Temsilci'),
  ];

  static const sampleCustomers = [
    FakeCustomer(
      Customer(
        id: 'C001',
        code: 'C001',
        name: 'Güzellik Dünyası Kozmetik',
        city: 'İstanbul',
        priceListId: 2,
        priceListName: 'Bayi',
      ),
      taxNumber: '1234567890',
      hasActiveDealerUser: true,
    ),
    FakeCustomer(
      Customer(id: 'C002', code: 'C002', name: 'Işıl Parfümeri', city: 'İzmir'),
      taxNumber: '2345678901',
    ),
    FakeCustomer(
      Customer(
        id: 'C003',
        code: 'C003',
        name: 'Anadolu Ecza Deposu',
        city: 'Ankara',
        priceListId: 2,
        priceListName: 'Bayi',
      ),
      taxNumber: '3456789012',
      salesRepUserId: 7,
    ),
    FakeCustomer(
      Customer(id: 'C004', code: 'C004', name: 'Çiçek Market', city: 'Bursa'),
    ),
  ];

  @override
  Future<CustomerPage> getCustomers(CustomerQuery query) async {
    final term = normalizeForSearch(query.search.trim());
    final matches = _customers
        .where((c) => !query.activeOnly || c.customer.isActive)
        .where((c) => term.isEmpty || c.matches(term))
        .map((c) => c.customer)
        .toList()
      ..sort((a, b) =>
          normalizeForSearch(a.name).compareTo(normalizeForSearch(b.name)));

    return CustomerPage(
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
  Future<CustomerDetail> getCustomer(String id) async =>
      _detail(_find(id) ?? (throw _fail(404, 'Müşteri bulunamadı.')));

  @override
  Future<CustomerDetail> createCustomer(CustomerDraft draft) async {
    _validate(draft, checkCode: true);
    final code = draft.code.trim();
    if (_customers.any((c) => c.customer.code == code)) {
      throw _fail(409, 'Bu müşteri koduyla kayıtlı bir müşteri zaten var.');
    }
    final created = _fromDraft('N${_nextId++}', code, draft, version: 1);
    _customers.add(created);
    return _detail(created);
  }

  @override
  Future<CustomerDetail> updateCustomer(
    String id,
    CustomerDraft draft, {
    required String rowVersion,
  }) async {
    final index = _customers.indexWhere((c) => c.customer.id == id);
    if (index < 0) throw _fail(404, 'Müşteri bulunamadı.');
    _validate(draft, checkCode: false);
    final current = _customers[index];
    if ('${current.version}' != rowVersion) {
      throw _fail(
          409,
          'Kayıt siz düzenlerken başka biri tarafından '
          'değiştirildi. Sayfayı yenileyip tekrar deneyin.');
    }
    final updated = _fromDraft(id, current.customer.code, draft,
        version: current.version + 1,
        hasActiveDealerUser: current.hasActiveDealerUser);
    _customers[index] = updated;
    return _detail(updated);
  }

  @override
  Future<void> deleteCustomer(String id) async {
    final current = _find(id) ?? (throw _fail(404, 'Müşteri bulunamadı.'));
    if (current.hasActiveDealerUser) {
      throw _fail(
          409,
          'Bu müşteriye bağlı aktif bayi kullanıcısı var; '
          'önce kullanıcıyı pasif yapın.');
    }
    _customers.remove(current);
    _deleted.insert(
      0,
      DeletedCustomer(
        id: id,
        code: current.customer.code,
        name: current.customer.name,
        city: current.customer.city,
        deletedAt: DateTime.now().toUtc(),
        rowVersion: '${current.version + 1}',
      ),
    );
  }

  @override
  Future<PagedResult<DeletedCustomer>> getDeletedCustomers({
    String search = '',
    int page = 1,
  }) async {
    const pageSize = 30;
    final term = normalizeForSearch(search);
    final matches = _deleted
        .where((c) =>
            normalizeForSearch(c.code).contains(term) ||
            normalizeForSearch(c.name).contains(term))
        .toList();
    return PagedResult(
      items: matches.skip((page - 1) * pageSize).take(pageSize).toList(),
      page: page,
      pageSize: pageSize,
      totalCount: matches.length,
    );
  }

  @override
  Future<void> anonymizeCustomer(
    String id, {
    required String rowVersion,
  }) async {
    final index = _deleted.indexWhere((c) => c.id == id);
    if (index < 0) throw _fail(404, 'Müşteri bulunamadı.');
    final current = _deleted[index];
    if (current.isAnonymized) {
      throw _fail(409, 'Müşteri zaten anonimleştirilmiş.');
    }
    if (current.rowVersion != rowVersion) {
      throw _fail(
          409,
          'Kayıt siz düzenlerken başka biri tarafından '
          'değiştirildi. Sayfayı yenileyip tekrar deneyin.');
    }
    _deleted[index] = DeletedCustomer(
      id: id,
      code: 'ANON-$id',
      name: 'Anonim müşteri #$id',
      deletedAt: current.deletedAt,
      anonymizedAt: DateTime.now().toUtc(),
      rowVersion: '$rowVersion+',
    );
  }

  @override
  Future<List<LookupOption>> getPriceListOptions() async => priceLists;

  @override
  Future<List<LookupOption>> getSalesRepOptions() async => salesReps;

  FakeCustomer? _find(String id) =>
      _customers.where((c) => c.customer.id == id).firstOrNull;

  void _validate(CustomerDraft d, {required bool checkCode}) {
    final errors = <String, String?>{
      if (checkCode) 'Code': CustomerRules.code(d.code),
      'Title': CustomerRules.name(d.name),
      'TaxNumber': CustomerRules.taxNumber(d.taxNumber),
      'Email': CustomerRules.email(d.email),
      if (d.priceListId != null &&
          !priceLists.any((p) => p.id == d.priceListId))
        'PriceListId': 'Seçilen fiyat listesi bulunamadı.',
    }..removeWhere((_, v) => v == null);
    if (errors.isNotEmpty) {
      throw _fail(400, 'Girilen bilgiler geçersiz.', errors: {
        for (final e in errors.entries) e.key: [e.value],
      });
    }
  }

  FakeCustomer _fromDraft(
    String id,
    String code,
    CustomerDraft d, {
    required int version,
    bool hasActiveDealerUser = false,
  }) {
    String? clean(String? v) => v == null || v.trim().isEmpty ? null : v.trim();
    return FakeCustomer(
      Customer(
        id: id,
        code: code,
        name: d.name.trim(),
        city: clean(d.city),
        priceListId: d.priceListId,
        priceListName:
            priceLists.where((p) => p.id == d.priceListId).firstOrNull?.name,
        isActive: d.isActive,
      ),
      taxNumber: clean(d.taxNumber),
      taxOffice: clean(d.taxOffice),
      phone: clean(d.phone),
      email: clean(d.email),
      address: clean(d.address),
      salesRepUserId: d.salesRepUserId,
      hasActiveDealerUser: hasActiveDealerUser,
      version: version,
    );
  }

  CustomerDetail _detail(FakeCustomer c) => CustomerDetail(
        id: c.customer.id,
        code: c.customer.code,
        name: c.customer.name,
        city: c.customer.city,
        priceListId: c.customer.priceListId,
        priceListName: c.customer.priceListName,
        isActive: c.customer.isActive,
        taxNumber: c.taxNumber,
        taxOffice: c.taxOffice,
        phone: c.phone,
        email: c.email,
        address: c.address,
        salesRepUserId: c.salesRepUserId,
        salesRepName:
            salesReps.where((r) => r.id == c.salesRepUserId).firstOrNull?.name,
        rowVersion: '${c.version}',
      );

  static Exception _fail(int status, String title,
          {Map<String, List<String?>>? errors}) =>
      fakeProblem(status, title, path: '/customers', errors: errors);
}

/// Sahte veride musteri ve yalnizca ayrintida/aramada kullanilan bilgiler
/// (listede gonderilmez).
class FakeCustomer {
  const FakeCustomer(
    this.customer, {
    this.taxNumber,
    this.taxOffice,
    this.phone,
    this.email,
    this.address,
    this.salesRepUserId,
    this.hasActiveDealerUser = false,
    this.version = 1,
  });

  final Customer customer;
  final String? taxNumber;
  final String? taxOffice;
  final String? phone;
  final String? email;
  final String? address;
  final int? salesRepUserId;

  /// Sunucudaki "bagli aktif bayi kullanicisi varsa silinemez" kurali icin.
  final bool hasActiveDealerUser;

  /// Sunucudaki RowVersion yerine.
  final int version;

  bool matches(String normalizedTerm) =>
      normalizeForSearch(customer.code).contains(normalizedTerm) ||
      normalizeForSearch(customer.name).contains(normalizedTerm) ||
      normalizeForSearch(customer.city ?? '').contains(normalizedTerm) ||
      (taxNumber?.startsWith(normalizedTerm) ?? false);
}
