import '../../../core/text/turkish_text.dart';
import '../domain/customer.dart';
import '../domain/customer_query.dart';
import '../domain/customer_repository.dart';

/// Ornek musterilerle calisir (USE_FAKE_API=true ve testler). Musteri
/// fiyatlari ornek katalogda (FakeCatalogData); fiyat sunucuda cozulur
/// (D-032). Arama ve sayfalama sunucudakiyle ayni kurallarla.
class FakeCustomerRepository implements CustomerRepository {
  FakeCustomerRepository({List<FakeCustomer>? customers})
      : _customers = customers ?? sampleCustomers;

  final List<FakeCustomer> _customers;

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
}

/// Sahte veride musteri ve yalnizca aramada kullanilan vergi numarasi
/// (listede gonderilmez).
class FakeCustomer {
  const FakeCustomer(this.customer, {this.taxNumber});

  final Customer customer;
  final String? taxNumber;

  bool matches(String normalizedTerm) =>
      normalizeForSearch(customer.code).contains(normalizedTerm) ||
      normalizeForSearch(customer.name).contains(normalizedTerm) ||
      normalizeForSearch(customer.city ?? '').contains(normalizedTerm) ||
      (taxNumber?.startsWith(normalizedTerm) ?? false);
}
