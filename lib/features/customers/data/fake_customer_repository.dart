import '../domain/customer.dart';
import '../domain/customer_repository.dart';

/// API hazir olana kadar ornek musterilerle calisir. Musteri fiyatlari ornek
/// katalogda (FakeCatalogData); fiyat sunucuda cozulur (D-032).
class FakeCustomerRepository implements CustomerRepository {
  static const _customers = [
    Customer(
      id: 'C001',
      name: 'Güzellik Dünyası Kozmetik',
      city: 'İstanbul',
      taxNumber: '1234567890',
      priceListName: 'Bayi',
    ),
    Customer(
      id: 'C002',
      name: 'Işıl Parfümeri',
      city: 'İzmir',
      taxNumber: '2345678901',
    ),
    Customer(
      id: 'C003',
      name: 'Anadolu Ecza Deposu',
      city: 'Ankara',
      taxNumber: '3456789012',
      priceListName: 'Bayi',
    ),
    Customer(id: 'C004', name: 'Çiçek Market', city: 'Bursa'),
  ];

  @override
  Future<List<Customer>> getCustomers() async => _customers;
}
