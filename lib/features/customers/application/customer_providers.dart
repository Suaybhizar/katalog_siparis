import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/database/app_database_provider.dart';
import '../../../core/database/offline_fallback_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/connection_status.dart';
import '../../auth/application/auth_controller.dart';
import '../data/api_customer_repository.dart';
import '../data/fake_customer_repository.dart';
import '../data/offline_customer_repository.dart';
import '../domain/customer.dart';
import '../domain/customer_query.dart';
import '../domain/customer_repository.dart';

/// Yalnizca sunucu; cihazdaki veriye bakmaz (esitleme icin).
final remoteCustomerRepositoryProvider = Provider<CustomerRepository>((ref) {
  if (Env.useFakeApi) return FakeCustomerRepository();
  return ApiCustomerRepository(ref.watch(dioProvider));
});

/// Baglanti yoksa musteri listesi cihazdan gelir (D-050).
final customerRepositoryProvider = Provider<CustomerRepository>((ref) {
  final remote = ref.watch(remoteCustomerRepositoryProvider);
  final db = ref.watch(appDatabaseProvider);
  final fallback = ref.watch(offlineFallbackProvider);
  if (db == null || fallback == null) return remote;
  return OfflineFirstCustomerRepository(remote, db, fallback);
});

/// Musteri listesinin nerede kullanildigi. Secim ekrani yalnizca aktif
/// musterileri, yonetim ekrani hepsini gosterir; aramalari birbirinden
/// bagimsizdir.
enum CustomerListScope {
  selection(activeOnly: true),
  management(activeOnly: false);

  const CustomerListScope({required this.activeOnly});

  final bool activeOnly;
}

/// Aranan metin. Arama alani yazmayi 300 ms bekleyip buraya yazar.
final customerSearchQueryProvider =
    StateProvider.family<String, CustomerListScope>((ref, scope) => '');

/// Yuklenmis sayfalar.
class CustomerListState {
  const CustomerListState({
    required this.items,
    required this.page,
    required this.totalCount,
    required this.hasMore,
    this.loadingMore = false,
    this.loadMoreError,
  });

  factory CustomerListState.first(CustomerPage page) => CustomerListState(
        items: page.items,
        page: page.page,
        totalCount: page.totalCount,
        hasMore: page.hasMore,
      );

  final List<Customer> items;
  final int page;
  final int totalCount;
  final bool hasMore;
  final bool loadingMore;

  /// Sonraki sayfa yuklenemediyse; liste yerinde kalir, altta "Tekrar dene".
  final Object? loadMoreError;

  CustomerListState copyWith({bool? loadingMore, Object? loadMoreError}) =>
      CustomerListState(
        items: items,
        page: page,
        totalCount: totalCount,
        hasMore: hasMore,
        loadingMore: loadingMore ?? this.loadingMore,
        loadMoreError: loadMoreError,
      );

  /// Sonraki sayfayi ekler. Arada veri degistiyse tekrar eden musteri atlanir.
  CustomerListState append(CustomerPage next) {
    final seen = {for (final c in items) c.id};
    return CustomerListState(
      items: [...items, ...next.items.where((c) => seen.add(c.id))],
      page: next.page,
      totalCount: next.totalCount,
      hasMore: next.hasMore,
    );
  }
}

/// Sayfali musteri listesi (sonsuz kaydirma). Arama veya oturum degisince
/// ilk sayfa yeniden yuklenir; eski isteklerin yaniti atilir.
class CustomerListController
    extends FamilyAsyncNotifier<CustomerListState, CustomerListScope> {
  int _generation = 0;

  CustomerQuery _query({int page = 1}) => CustomerQuery(
        search: ref.read(customerSearchQueryProvider(arg)).trim(),
        activeOnly: arg.activeOnly,
        page: page,
      );

  @override
  Future<CustomerListState> build(CustomerListScope arg) async {
    _generation++;
    // Gorunen musteriler kullaniciya gore degisir (D-036).
    ref.watch(currentUserProvider.select((u) => u?.id));
    ref.watch(customerSearchQueryProvider(arg));
    ref.watch(connectionProvider);
    final page =
        await ref.watch(customerRepositoryProvider).getCustomers(_query());
    return CustomerListState.first(page);
  }

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null ||
        state.isLoading ||
        !current.hasMore ||
        current.loadingMore) {
      return;
    }

    final generation = _generation;
    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final next = await ref
          .read(customerRepositoryProvider)
          .getCustomers(_query(page: current.page + 1));
      if (generation != _generation) return;
      state = AsyncData(current.append(next));
    } catch (error) {
      if (generation != _generation) return;
      state = AsyncData(current.copyWith(loadMoreError: error));
    }
  }
}

final customerListProvider = AsyncNotifierProvider.family<
    CustomerListController,
    CustomerListState,
    CustomerListScope>(CustomerListController.new);

/// Siparisin verilecegi musteri. Katalog ve sepet fiyatlari buna gore
/// sunucuda cozulur; secilmezse genel fiyat.
final selectedCustomerProvider = StateProvider<Customer?>((ref) => null);

/// Bayinin kendi musteri kaydi. Sunucu bayiye yalnizca kendini dondurur;
/// yine de kimlikle eslestirilir. Bulunamazsa null.
Future<Customer?> findOwnCustomer(
  CustomerRepository repository,
  String customerId,
) async {
  final page = await repository.getCustomers(
    const CustomerQuery(pageSize: CustomerQuery.maxPageSize),
  );
  return page.items.where((c) => c.id == customerId).firstOrNull;
}

/// Bayinin musterisini kendi kaydina sabitler. Kayit alinamazsa hata
/// durumunda kalir; sepet ve urun ekrani "Tekrar dene" gosterir.
class OwnCustomerController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  /// Oturum degisince ve tekrar denemede cagrilir. Bayi degilse bir sey yapmaz.
  Future<void> load() async {
    final user = ref.read(currentUserProvider);
    final customerId = user?.role.isDealer == true ? user!.customerId : null;
    if (customerId == null) {
      state = const AsyncData(null);
      return;
    }
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() async {
      final own = await findOwnCustomer(
          ref.read(customerRepositoryProvider), customerId);
      return own ?? (throw StateError('Müşteri kaydı bulunamadı.'));
    });
    // Istek surerken baska kullanici girdiyse sonuc atilir.
    if (ref.read(currentUserProvider)?.id != user!.id) return;
    if (result case AsyncData(:final value)) {
      ref.read(selectedCustomerProvider.notifier).state = value;
      state = const AsyncData(null);
    } else {
      state = AsyncError(result.error!, result.stackTrace!);
    }
  }
}

final ownCustomerProvider =
    NotifierProvider<OwnCustomerController, AsyncValue<void>>(
        OwnCustomerController.new);
