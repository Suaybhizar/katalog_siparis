import 'customer.dart';

/// Arayuz domain katmaninda: application katmani veri kaynagini bilmez,
/// testte ve API hazir olana kadar Fake uygulama kullanilir.
abstract interface class CustomerRepository {
  Future<List<Customer>> getCustomers();
}
