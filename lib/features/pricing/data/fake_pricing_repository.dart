import '../../../core/network/fake_problem.dart';
import '../../../core/text/turkish_text.dart';
import '../../catalog/data/fake_catalog_data.dart';
import '../domain/price_list.dart';
import '../domain/pricing_repository.dart';

/// Ornek fiyat listeleriyle bellekte calisir (USE_FAKE_API=true ve testler).
/// Kurallar sunucudakiyle ayni (PriceListService): tek varsayilan liste,
/// varsayilan isaret kaldirilamaz (400), varsayilan veya musteriye atanmis
/// liste silinemez (409), eski rowVersion 409, ad tekil (409).
class FakePricingRepository implements PricingRepository {
  FakePricingRepository({List<FakePriceList>? lists, DateTime Function()? now})
      : _lists = [...(lists ?? sampleLists())],
        _now = now ?? DateTime.now;

  final List<FakePriceList> _lists;
  final DateTime Function() _now;
  int _version = 1;

  /// Ornek katalogdaki urunler (id = urun no, temel fiyat = genel fiyat).
  static final List<ProductOption> products = [
    for (final r in FakeCatalogData.rows)
      ProductOption(
        id: r.$1,
        barcode: FakeCatalogData.barcodeOf(r.$1),
        name: r.$2,
        brandName: FakeCatalogData.brands.firstWhere((b) => b.id == r.$3).name,
        basePriceKurus: r.$5,
      ),
  ];

  /// Seed ile ayni: Genel Liste (varsayilan, tum urunler) ve Bayi (ilk 15
  /// urun %10 indirimli, C001 ve C003'e atanmis).
  static List<FakePriceList> sampleLists() => [
        FakePriceList(
          id: 1,
          name: 'Genel Liste',
          isDefault: true,
          prices: {for (final p in products) p.id: p.basePriceKurus},
        ),
        FakePriceList(
          id: 2,
          name: 'Bayi',
          customerCount: FakeCatalogData.dealerListCustomers.length,
          prices: {
            for (final p
                in products.take(FakeCatalogData.dealerListProductCount))
              p.id: FakeCatalogData.dealerPrice(p.basePriceKurus),
          },
        ),
      ];

  @override
  Future<List<PriceList>> getPriceLists() async {
    final sorted = [..._lists]..sort((a, b) {
        if (a.isDefault != b.isDefault) return a.isDefault ? -1 : 1;
        return normalizeForSearch(a.name).compareTo(normalizeForSearch(b.name));
      });
    return [for (final l in sorted) _toModel(l)];
  }

  @override
  Future<PriceList> getPriceList(int id) async => _toModel(_find(id));

  @override
  Future<PriceList> createPriceList(PriceListDraft draft) async {
    _validate(draft);
    _ensureUniqueName(draft.name, exceptId: null);
    final nextId = _lists.fold(0, (max, l) => l.id > max ? l.id : max) + 1;
    final list = FakePriceList(id: nextId, name: draft.name.trim(), prices: {});
    _apply(list, draft);
    _lists.add(list);
    return _toModel(list);
  }

  @override
  Future<PriceList> updatePriceList(
    int id,
    PriceListDraft draft, {
    required String rowVersion,
  }) async {
    final list = _find(id);
    if (list.isDefault && !draft.isDefault) {
      throw _fail(400, 'Girilen bilgiler geçersiz.', errors: {
        'isDefault': [
          'Varsayılan listeyi kaldırmak için başka bir listeyi varsayılan yapın.',
        ],
      });
    }
    if (list.rowVersion != rowVersion) {
      throw _fail(
          409, 'Kayıt başka bir işlemle değişti, lütfen tekrar deneyin.');
    }
    _validate(draft);
    _ensureUniqueName(draft.name, exceptId: id);
    _apply(list, draft);
    return _toModel(list);
  }

  @override
  Future<void> deletePriceList(int id) async {
    final list = _find(id);
    if (list.isDefault) {
      throw _fail(
        409,
        'Varsayılan fiyat listesi silinemez; önce başka bir listeyi '
        'varsayılan yapın.',
      );
    }
    if (list.customerCount > 0) {
      throw _fail(
        409,
        'Bu fiyat listesi ${list.customerCount} müşteriye atanmış; önce '
        'müşterilerin listesini değiştirin.',
      );
    }
    _lists.remove(list);
  }

  @override
  Future<PricingPage<PriceListItem>> getItems(
    int listId, {
    String search = '',
    int page = 1,
    int pageSize = 30,
  }) async {
    final list = _find(listId);
    final term = normalizeForSearch(search.trim());
    final matches = [
      for (final p in products)
        if (list.prices.containsKey(p.id) &&
            (term.isEmpty || _matches(p, term)))
          _item(p, list.prices[p.id]!),
    ]..sort((a, b) => normalizeForSearch(a.productName)
        .compareTo(normalizeForSearch(b.productName)));
    return PricingPage(
      items: matches.skip((page - 1) * pageSize).take(pageSize).toList(),
      page: page,
      pageSize: pageSize,
      totalCount: matches.length,
    );
  }

  @override
  Future<PriceListItem> upsertItem(
    int listId,
    int productId,
    int priceKurus,
  ) async {
    final list = _find(listId);
    final product = _product(productId);
    final error = PricingRules.price(priceKurus);
    if (error != null) {
      throw _fail(400, 'Girilen bilgiler geçersiz.', errors: {
        'price': [error],
      });
    }
    list.prices[productId] = priceKurus;
    return _item(product, priceKurus);
  }

  @override
  Future<void> deleteItem(int listId, int productId) async {
    final list = _find(listId);
    if (list.prices.remove(productId) == null) {
      throw _fail(404, 'Bu ürünün listede fiyatı yok.');
    }
  }

  @override
  Future<List<ProductOption>> searchProducts(String term) async {
    final normalized = normalizeForSearch(term.trim());
    if (normalized.isEmpty) return const [];
    return products.where((p) => _matches(p, normalized)).take(20).toList();
  }

  FakePriceList _find(int id) => _lists.firstWhere(
        (l) => l.id == id,
        orElse: () => throw _fail(404, 'Fiyat listesi bulunamadı.'),
      );

  ProductOption _product(int id) => products.firstWhere(
        (p) => p.id == id,
        orElse: () => throw _fail(404, 'Ürün bulunamadı.'),
      );

  static bool _matches(ProductOption p, String term) =>
      normalizeForSearch(p.name).contains(term) ||
      normalizeForSearch(p.brandName).contains(term) ||
      p.barcode.contains(term);

  static PriceListItem _item(ProductOption p, int priceKurus) => PriceListItem(
        productId: p.id,
        barcode: p.barcode,
        productName: p.name,
        brandName: p.brandName,
        basePriceKurus: p.basePriceKurus,
        priceKurus: priceKurus,
      );

  void _validate(PriceListDraft draft) {
    final errors = <String, List<String>>{
      if (PricingRules.name(draft.name) case final e?) 'name': [e],
      if (PricingRules.validity(draft.validFrom, draft.validTo) case final e?)
        'validTo': [e],
    };
    if (errors.isNotEmpty) {
      throw _fail(400, 'Girilen bilgiler geçersiz.', errors: errors);
    }
  }

  void _ensureUniqueName(String name, {required int? exceptId}) {
    final key = normalizeForSearch(name.trim());
    if (_lists
        .any((l) => l.id != exceptId && normalizeForSearch(l.name) == key)) {
      throw _fail(409, PricingRules.duplicateNameMessage);
    }
  }

  /// Taslagi uygular; varsayilan olursa digerleri birakilir (sunucuda ayni
  /// islemde).
  void _apply(FakePriceList list, PriceListDraft draft) {
    if (draft.isDefault) {
      for (final other in _lists) {
        if (other != list && other.isDefault) {
          other
            ..isDefault = false
            ..rowVersion = _nextVersion();
        }
      }
    }
    list
      ..name = draft.name.trim()
      ..isDefault = draft.isDefault
      ..validFrom = draft.validFrom?.toUtc()
      ..validTo = draft.validTo?.toUtc()
      ..rowVersion = _nextVersion();
  }

  String _nextVersion() => 'v${++_version}';

  PriceList _toModel(FakePriceList l) {
    final now = _now().toUtc();
    return PriceList(
      id: l.id,
      name: l.name,
      rowVersion: l.rowVersion,
      isDefault: l.isDefault,
      validFrom: l.validFrom,
      validTo: l.validTo,
      isCurrentlyValid: (l.validFrom == null || !now.isBefore(l.validFrom!)) &&
          (l.validTo == null || now.isBefore(l.validTo!)),
      itemCount: l.prices.length,
      customerCount: l.customerCount,
    );
  }

  static Exception _fail(int status, String title,
          {Map<String, List<String?>>? errors}) =>
      fakeProblem(status, title, path: '/price-lists', errors: errors);
}

/// Sahte veride fiyat listesi (degisebilir).
class FakePriceList {
  FakePriceList({
    required this.id,
    required this.name,
    required this.prices,
    this.isDefault = false,
    this.validFrom,
    this.validTo,
    this.customerCount = 0,
    this.rowVersion = 'v1',
  });

  final int id;
  String name;
  bool isDefault;
  DateTime? validFrom;
  DateTime? validTo;
  final int customerCount;
  String rowVersion;

  /// Urun id -> fiyat (kurus).
  final Map<int, int> prices;
}
