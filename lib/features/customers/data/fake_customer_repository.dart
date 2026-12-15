import '../domain/customer.dart';
import '../domain/customer_pricing.dart';
import '../domain/customer_repository.dart';

/// API hazir olana kadar ornek musterilerle calisir. Fiyatlar kurus cinsinden.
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

  static const _dealerList = {
    '8690000000011': 8290, // Nemlendirici Yuz Kremi
    '8690000000035': 13900, // Gunes Kremi
    '8690000000042': 4990, // Sampuan
    '8690000000059': 4590, // Sac Kremi
  };

  static const _pricing = {
    'C001': CustomerPricing(
      priceListPrices: _dealerList,
      specialPrices: {'8690000000066': 10500}, // Maskara
    ),
    'C002': CustomerPricing(
      specialPrices: {'8690000000073': 8900, '8690000000066': 11000},
    ),
    'C003': CustomerPricing(priceListPrices: _dealerList),
  };

  @override
  Future<List<Customer>> getCustomers() async => _customers;

  @override
  Future<CustomerPricing> getPricing(String customerId) async =>
      _pricing[customerId] ?? CustomerPricing.general;
}
