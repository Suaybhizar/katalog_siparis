// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $OfflineProductsTable extends OfflineProducts
    with TableInfo<$OfflineProductsTable, OfflineProductRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OfflineProductsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _barcodeMeta =
      const VerificationMeta('barcode');
  @override
  late final GeneratedColumn<String> barcode = GeneratedColumn<String>(
      'barcode', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _brandIdMeta =
      const VerificationMeta('brandId');
  @override
  late final GeneratedColumn<int> brandId = GeneratedColumn<int>(
      'brand_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _brandMeta = const VerificationMeta('brand');
  @override
  late final GeneratedColumn<String> brand = GeneratedColumn<String>(
      'brand', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _categoryIdMeta =
      const VerificationMeta('categoryId');
  @override
  late final GeneratedColumn<int> categoryId = GeneratedColumn<int>(
      'category_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _categoryMeta =
      const VerificationMeta('category');
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
      'category', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _priceKurusMeta =
      const VerificationMeta('priceKurus');
  @override
  late final GeneratedColumn<int> priceKurus = GeneratedColumn<int>(
      'price_kurus', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _priceSourceMeta =
      const VerificationMeta('priceSource');
  @override
  late final GeneratedColumn<String> priceSource = GeneratedColumn<String>(
      'price_source', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _basePriceKurusMeta =
      const VerificationMeta('basePriceKurus');
  @override
  late final GeneratedColumn<int> basePriceKurus = GeneratedColumn<int>(
      'base_price_kurus', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _vatRateMeta =
      const VerificationMeta('vatRate');
  @override
  late final GeneratedColumn<int> vatRate = GeneratedColumn<int>(
      'vat_rate', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _unitsPerCaseMeta =
      const VerificationMeta('unitsPerCase');
  @override
  late final GeneratedColumn<int> unitsPerCase = GeneratedColumn<int>(
      'units_per_case', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _imageUrlMeta =
      const VerificationMeta('imageUrl');
  @override
  late final GeneratedColumn<String> imageUrl = GeneratedColumn<String>(
      'image_url', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _thumbnailUrlMeta =
      const VerificationMeta('thumbnailUrl');
  @override
  late final GeneratedColumn<String> thumbnailUrl = GeneratedColumn<String>(
      'thumbnail_url', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _nameSearchMeta =
      const VerificationMeta('nameSearch');
  @override
  late final GeneratedColumn<String> nameSearch = GeneratedColumn<String>(
      'name_search', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _brandSearchMeta =
      const VerificationMeta('brandSearch');
  @override
  late final GeneratedColumn<String> brandSearch = GeneratedColumn<String>(
      'brand_search', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nameOrderMeta =
      const VerificationMeta('nameOrder');
  @override
  late final GeneratedColumn<int> nameOrder = GeneratedColumn<int>(
      'name_order', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        barcode,
        name,
        brandId,
        brand,
        categoryId,
        category,
        priceKurus,
        priceSource,
        basePriceKurus,
        vatRate,
        unitsPerCase,
        imageUrl,
        thumbnailUrl,
        nameSearch,
        brandSearch,
        nameOrder
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'offline_products';
  @override
  VerificationContext validateIntegrity(Insertable<OfflineProductRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('barcode')) {
      context.handle(_barcodeMeta,
          barcode.isAcceptableOrUnknown(data['barcode']!, _barcodeMeta));
    } else if (isInserting) {
      context.missing(_barcodeMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('brand_id')) {
      context.handle(_brandIdMeta,
          brandId.isAcceptableOrUnknown(data['brand_id']!, _brandIdMeta));
    } else if (isInserting) {
      context.missing(_brandIdMeta);
    }
    if (data.containsKey('brand')) {
      context.handle(
          _brandMeta, brand.isAcceptableOrUnknown(data['brand']!, _brandMeta));
    } else if (isInserting) {
      context.missing(_brandMeta);
    }
    if (data.containsKey('category_id')) {
      context.handle(
          _categoryIdMeta,
          categoryId.isAcceptableOrUnknown(
              data['category_id']!, _categoryIdMeta));
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('category')) {
      context.handle(_categoryMeta,
          category.isAcceptableOrUnknown(data['category']!, _categoryMeta));
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('price_kurus')) {
      context.handle(
          _priceKurusMeta,
          priceKurus.isAcceptableOrUnknown(
              data['price_kurus']!, _priceKurusMeta));
    } else if (isInserting) {
      context.missing(_priceKurusMeta);
    }
    if (data.containsKey('price_source')) {
      context.handle(
          _priceSourceMeta,
          priceSource.isAcceptableOrUnknown(
              data['price_source']!, _priceSourceMeta));
    } else if (isInserting) {
      context.missing(_priceSourceMeta);
    }
    if (data.containsKey('base_price_kurus')) {
      context.handle(
          _basePriceKurusMeta,
          basePriceKurus.isAcceptableOrUnknown(
              data['base_price_kurus']!, _basePriceKurusMeta));
    }
    if (data.containsKey('vat_rate')) {
      context.handle(_vatRateMeta,
          vatRate.isAcceptableOrUnknown(data['vat_rate']!, _vatRateMeta));
    } else if (isInserting) {
      context.missing(_vatRateMeta);
    }
    if (data.containsKey('units_per_case')) {
      context.handle(
          _unitsPerCaseMeta,
          unitsPerCase.isAcceptableOrUnknown(
              data['units_per_case']!, _unitsPerCaseMeta));
    }
    if (data.containsKey('image_url')) {
      context.handle(_imageUrlMeta,
          imageUrl.isAcceptableOrUnknown(data['image_url']!, _imageUrlMeta));
    }
    if (data.containsKey('thumbnail_url')) {
      context.handle(
          _thumbnailUrlMeta,
          thumbnailUrl.isAcceptableOrUnknown(
              data['thumbnail_url']!, _thumbnailUrlMeta));
    }
    if (data.containsKey('name_search')) {
      context.handle(
          _nameSearchMeta,
          nameSearch.isAcceptableOrUnknown(
              data['name_search']!, _nameSearchMeta));
    } else if (isInserting) {
      context.missing(_nameSearchMeta);
    }
    if (data.containsKey('brand_search')) {
      context.handle(
          _brandSearchMeta,
          brandSearch.isAcceptableOrUnknown(
              data['brand_search']!, _brandSearchMeta));
    } else if (isInserting) {
      context.missing(_brandSearchMeta);
    }
    if (data.containsKey('name_order')) {
      context.handle(_nameOrderMeta,
          nameOrder.isAcceptableOrUnknown(data['name_order']!, _nameOrderMeta));
    } else if (isInserting) {
      context.missing(_nameOrderMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {barcode};
  @override
  OfflineProductRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OfflineProductRow(
      barcode: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}barcode'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      brandId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}brand_id'])!,
      brand: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}brand'])!,
      categoryId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}category_id'])!,
      category: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category'])!,
      priceKurus: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}price_kurus'])!,
      priceSource: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}price_source'])!,
      basePriceKurus: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}base_price_kurus']),
      vatRate: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}vat_rate'])!,
      unitsPerCase: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}units_per_case']),
      imageUrl: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}image_url']),
      thumbnailUrl: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}thumbnail_url']),
      nameSearch: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name_search'])!,
      brandSearch: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}brand_search'])!,
      nameOrder: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}name_order'])!,
    );
  }

  @override
  $OfflineProductsTable createAlias(String alias) {
    return $OfflineProductsTable(attachedDatabase, alias);
  }
}

class OfflineProductRow extends DataClass
    implements Insertable<OfflineProductRow> {
  final String barcode;
  final String name;
  final int brandId;
  final String brand;
  final int categoryId;
  final String category;
  final int priceKurus;
  final String priceSource;
  final int? basePriceKurus;
  final int vatRate;
  final int? unitsPerCase;
  final String? imageUrl;
  final String? thumbnailUrl;

  /// normalizeForSearch uygulanmis ad ve marka.
  final String nameSearch;
  final String brandSearch;

  /// Turkce alfabeye gore ad sirasi; esitlemede hesaplanir (SQLite bilmez).
  final int nameOrder;
  const OfflineProductRow(
      {required this.barcode,
      required this.name,
      required this.brandId,
      required this.brand,
      required this.categoryId,
      required this.category,
      required this.priceKurus,
      required this.priceSource,
      this.basePriceKurus,
      required this.vatRate,
      this.unitsPerCase,
      this.imageUrl,
      this.thumbnailUrl,
      required this.nameSearch,
      required this.brandSearch,
      required this.nameOrder});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['barcode'] = Variable<String>(barcode);
    map['name'] = Variable<String>(name);
    map['brand_id'] = Variable<int>(brandId);
    map['brand'] = Variable<String>(brand);
    map['category_id'] = Variable<int>(categoryId);
    map['category'] = Variable<String>(category);
    map['price_kurus'] = Variable<int>(priceKurus);
    map['price_source'] = Variable<String>(priceSource);
    if (!nullToAbsent || basePriceKurus != null) {
      map['base_price_kurus'] = Variable<int>(basePriceKurus);
    }
    map['vat_rate'] = Variable<int>(vatRate);
    if (!nullToAbsent || unitsPerCase != null) {
      map['units_per_case'] = Variable<int>(unitsPerCase);
    }
    if (!nullToAbsent || imageUrl != null) {
      map['image_url'] = Variable<String>(imageUrl);
    }
    if (!nullToAbsent || thumbnailUrl != null) {
      map['thumbnail_url'] = Variable<String>(thumbnailUrl);
    }
    map['name_search'] = Variable<String>(nameSearch);
    map['brand_search'] = Variable<String>(brandSearch);
    map['name_order'] = Variable<int>(nameOrder);
    return map;
  }

  OfflineProductsCompanion toCompanion(bool nullToAbsent) {
    return OfflineProductsCompanion(
      barcode: Value(barcode),
      name: Value(name),
      brandId: Value(brandId),
      brand: Value(brand),
      categoryId: Value(categoryId),
      category: Value(category),
      priceKurus: Value(priceKurus),
      priceSource: Value(priceSource),
      basePriceKurus: basePriceKurus == null && nullToAbsent
          ? const Value.absent()
          : Value(basePriceKurus),
      vatRate: Value(vatRate),
      unitsPerCase: unitsPerCase == null && nullToAbsent
          ? const Value.absent()
          : Value(unitsPerCase),
      imageUrl: imageUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(imageUrl),
      thumbnailUrl: thumbnailUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(thumbnailUrl),
      nameSearch: Value(nameSearch),
      brandSearch: Value(brandSearch),
      nameOrder: Value(nameOrder),
    );
  }

  factory OfflineProductRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OfflineProductRow(
      barcode: serializer.fromJson<String>(json['barcode']),
      name: serializer.fromJson<String>(json['name']),
      brandId: serializer.fromJson<int>(json['brandId']),
      brand: serializer.fromJson<String>(json['brand']),
      categoryId: serializer.fromJson<int>(json['categoryId']),
      category: serializer.fromJson<String>(json['category']),
      priceKurus: serializer.fromJson<int>(json['priceKurus']),
      priceSource: serializer.fromJson<String>(json['priceSource']),
      basePriceKurus: serializer.fromJson<int?>(json['basePriceKurus']),
      vatRate: serializer.fromJson<int>(json['vatRate']),
      unitsPerCase: serializer.fromJson<int?>(json['unitsPerCase']),
      imageUrl: serializer.fromJson<String?>(json['imageUrl']),
      thumbnailUrl: serializer.fromJson<String?>(json['thumbnailUrl']),
      nameSearch: serializer.fromJson<String>(json['nameSearch']),
      brandSearch: serializer.fromJson<String>(json['brandSearch']),
      nameOrder: serializer.fromJson<int>(json['nameOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'barcode': serializer.toJson<String>(barcode),
      'name': serializer.toJson<String>(name),
      'brandId': serializer.toJson<int>(brandId),
      'brand': serializer.toJson<String>(brand),
      'categoryId': serializer.toJson<int>(categoryId),
      'category': serializer.toJson<String>(category),
      'priceKurus': serializer.toJson<int>(priceKurus),
      'priceSource': serializer.toJson<String>(priceSource),
      'basePriceKurus': serializer.toJson<int?>(basePriceKurus),
      'vatRate': serializer.toJson<int>(vatRate),
      'unitsPerCase': serializer.toJson<int?>(unitsPerCase),
      'imageUrl': serializer.toJson<String?>(imageUrl),
      'thumbnailUrl': serializer.toJson<String?>(thumbnailUrl),
      'nameSearch': serializer.toJson<String>(nameSearch),
      'brandSearch': serializer.toJson<String>(brandSearch),
      'nameOrder': serializer.toJson<int>(nameOrder),
    };
  }

  OfflineProductRow copyWith(
          {String? barcode,
          String? name,
          int? brandId,
          String? brand,
          int? categoryId,
          String? category,
          int? priceKurus,
          String? priceSource,
          Value<int?> basePriceKurus = const Value.absent(),
          int? vatRate,
          Value<int?> unitsPerCase = const Value.absent(),
          Value<String?> imageUrl = const Value.absent(),
          Value<String?> thumbnailUrl = const Value.absent(),
          String? nameSearch,
          String? brandSearch,
          int? nameOrder}) =>
      OfflineProductRow(
        barcode: barcode ?? this.barcode,
        name: name ?? this.name,
        brandId: brandId ?? this.brandId,
        brand: brand ?? this.brand,
        categoryId: categoryId ?? this.categoryId,
        category: category ?? this.category,
        priceKurus: priceKurus ?? this.priceKurus,
        priceSource: priceSource ?? this.priceSource,
        basePriceKurus:
            basePriceKurus.present ? basePriceKurus.value : this.basePriceKurus,
        vatRate: vatRate ?? this.vatRate,
        unitsPerCase:
            unitsPerCase.present ? unitsPerCase.value : this.unitsPerCase,
        imageUrl: imageUrl.present ? imageUrl.value : this.imageUrl,
        thumbnailUrl:
            thumbnailUrl.present ? thumbnailUrl.value : this.thumbnailUrl,
        nameSearch: nameSearch ?? this.nameSearch,
        brandSearch: brandSearch ?? this.brandSearch,
        nameOrder: nameOrder ?? this.nameOrder,
      );
  OfflineProductRow copyWithCompanion(OfflineProductsCompanion data) {
    return OfflineProductRow(
      barcode: data.barcode.present ? data.barcode.value : this.barcode,
      name: data.name.present ? data.name.value : this.name,
      brandId: data.brandId.present ? data.brandId.value : this.brandId,
      brand: data.brand.present ? data.brand.value : this.brand,
      categoryId:
          data.categoryId.present ? data.categoryId.value : this.categoryId,
      category: data.category.present ? data.category.value : this.category,
      priceKurus:
          data.priceKurus.present ? data.priceKurus.value : this.priceKurus,
      priceSource:
          data.priceSource.present ? data.priceSource.value : this.priceSource,
      basePriceKurus: data.basePriceKurus.present
          ? data.basePriceKurus.value
          : this.basePriceKurus,
      vatRate: data.vatRate.present ? data.vatRate.value : this.vatRate,
      unitsPerCase: data.unitsPerCase.present
          ? data.unitsPerCase.value
          : this.unitsPerCase,
      imageUrl: data.imageUrl.present ? data.imageUrl.value : this.imageUrl,
      thumbnailUrl: data.thumbnailUrl.present
          ? data.thumbnailUrl.value
          : this.thumbnailUrl,
      nameSearch:
          data.nameSearch.present ? data.nameSearch.value : this.nameSearch,
      brandSearch:
          data.brandSearch.present ? data.brandSearch.value : this.brandSearch,
      nameOrder: data.nameOrder.present ? data.nameOrder.value : this.nameOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OfflineProductRow(')
          ..write('barcode: $barcode, ')
          ..write('name: $name, ')
          ..write('brandId: $brandId, ')
          ..write('brand: $brand, ')
          ..write('categoryId: $categoryId, ')
          ..write('category: $category, ')
          ..write('priceKurus: $priceKurus, ')
          ..write('priceSource: $priceSource, ')
          ..write('basePriceKurus: $basePriceKurus, ')
          ..write('vatRate: $vatRate, ')
          ..write('unitsPerCase: $unitsPerCase, ')
          ..write('imageUrl: $imageUrl, ')
          ..write('thumbnailUrl: $thumbnailUrl, ')
          ..write('nameSearch: $nameSearch, ')
          ..write('brandSearch: $brandSearch, ')
          ..write('nameOrder: $nameOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      barcode,
      name,
      brandId,
      brand,
      categoryId,
      category,
      priceKurus,
      priceSource,
      basePriceKurus,
      vatRate,
      unitsPerCase,
      imageUrl,
      thumbnailUrl,
      nameSearch,
      brandSearch,
      nameOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OfflineProductRow &&
          other.barcode == this.barcode &&
          other.name == this.name &&
          other.brandId == this.brandId &&
          other.brand == this.brand &&
          other.categoryId == this.categoryId &&
          other.category == this.category &&
          other.priceKurus == this.priceKurus &&
          other.priceSource == this.priceSource &&
          other.basePriceKurus == this.basePriceKurus &&
          other.vatRate == this.vatRate &&
          other.unitsPerCase == this.unitsPerCase &&
          other.imageUrl == this.imageUrl &&
          other.thumbnailUrl == this.thumbnailUrl &&
          other.nameSearch == this.nameSearch &&
          other.brandSearch == this.brandSearch &&
          other.nameOrder == this.nameOrder);
}

class OfflineProductsCompanion extends UpdateCompanion<OfflineProductRow> {
  final Value<String> barcode;
  final Value<String> name;
  final Value<int> brandId;
  final Value<String> brand;
  final Value<int> categoryId;
  final Value<String> category;
  final Value<int> priceKurus;
  final Value<String> priceSource;
  final Value<int?> basePriceKurus;
  final Value<int> vatRate;
  final Value<int?> unitsPerCase;
  final Value<String?> imageUrl;
  final Value<String?> thumbnailUrl;
  final Value<String> nameSearch;
  final Value<String> brandSearch;
  final Value<int> nameOrder;
  final Value<int> rowid;
  const OfflineProductsCompanion({
    this.barcode = const Value.absent(),
    this.name = const Value.absent(),
    this.brandId = const Value.absent(),
    this.brand = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.category = const Value.absent(),
    this.priceKurus = const Value.absent(),
    this.priceSource = const Value.absent(),
    this.basePriceKurus = const Value.absent(),
    this.vatRate = const Value.absent(),
    this.unitsPerCase = const Value.absent(),
    this.imageUrl = const Value.absent(),
    this.thumbnailUrl = const Value.absent(),
    this.nameSearch = const Value.absent(),
    this.brandSearch = const Value.absent(),
    this.nameOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OfflineProductsCompanion.insert({
    required String barcode,
    required String name,
    required int brandId,
    required String brand,
    required int categoryId,
    required String category,
    required int priceKurus,
    required String priceSource,
    this.basePriceKurus = const Value.absent(),
    required int vatRate,
    this.unitsPerCase = const Value.absent(),
    this.imageUrl = const Value.absent(),
    this.thumbnailUrl = const Value.absent(),
    required String nameSearch,
    required String brandSearch,
    required int nameOrder,
    this.rowid = const Value.absent(),
  })  : barcode = Value(barcode),
        name = Value(name),
        brandId = Value(brandId),
        brand = Value(brand),
        categoryId = Value(categoryId),
        category = Value(category),
        priceKurus = Value(priceKurus),
        priceSource = Value(priceSource),
        vatRate = Value(vatRate),
        nameSearch = Value(nameSearch),
        brandSearch = Value(brandSearch),
        nameOrder = Value(nameOrder);
  static Insertable<OfflineProductRow> custom({
    Expression<String>? barcode,
    Expression<String>? name,
    Expression<int>? brandId,
    Expression<String>? brand,
    Expression<int>? categoryId,
    Expression<String>? category,
    Expression<int>? priceKurus,
    Expression<String>? priceSource,
    Expression<int>? basePriceKurus,
    Expression<int>? vatRate,
    Expression<int>? unitsPerCase,
    Expression<String>? imageUrl,
    Expression<String>? thumbnailUrl,
    Expression<String>? nameSearch,
    Expression<String>? brandSearch,
    Expression<int>? nameOrder,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (barcode != null) 'barcode': barcode,
      if (name != null) 'name': name,
      if (brandId != null) 'brand_id': brandId,
      if (brand != null) 'brand': brand,
      if (categoryId != null) 'category_id': categoryId,
      if (category != null) 'category': category,
      if (priceKurus != null) 'price_kurus': priceKurus,
      if (priceSource != null) 'price_source': priceSource,
      if (basePriceKurus != null) 'base_price_kurus': basePriceKurus,
      if (vatRate != null) 'vat_rate': vatRate,
      if (unitsPerCase != null) 'units_per_case': unitsPerCase,
      if (imageUrl != null) 'image_url': imageUrl,
      if (thumbnailUrl != null) 'thumbnail_url': thumbnailUrl,
      if (nameSearch != null) 'name_search': nameSearch,
      if (brandSearch != null) 'brand_search': brandSearch,
      if (nameOrder != null) 'name_order': nameOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OfflineProductsCompanion copyWith(
      {Value<String>? barcode,
      Value<String>? name,
      Value<int>? brandId,
      Value<String>? brand,
      Value<int>? categoryId,
      Value<String>? category,
      Value<int>? priceKurus,
      Value<String>? priceSource,
      Value<int?>? basePriceKurus,
      Value<int>? vatRate,
      Value<int?>? unitsPerCase,
      Value<String?>? imageUrl,
      Value<String?>? thumbnailUrl,
      Value<String>? nameSearch,
      Value<String>? brandSearch,
      Value<int>? nameOrder,
      Value<int>? rowid}) {
    return OfflineProductsCompanion(
      barcode: barcode ?? this.barcode,
      name: name ?? this.name,
      brandId: brandId ?? this.brandId,
      brand: brand ?? this.brand,
      categoryId: categoryId ?? this.categoryId,
      category: category ?? this.category,
      priceKurus: priceKurus ?? this.priceKurus,
      priceSource: priceSource ?? this.priceSource,
      basePriceKurus: basePriceKurus ?? this.basePriceKurus,
      vatRate: vatRate ?? this.vatRate,
      unitsPerCase: unitsPerCase ?? this.unitsPerCase,
      imageUrl: imageUrl ?? this.imageUrl,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      nameSearch: nameSearch ?? this.nameSearch,
      brandSearch: brandSearch ?? this.brandSearch,
      nameOrder: nameOrder ?? this.nameOrder,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (barcode.present) {
      map['barcode'] = Variable<String>(barcode.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (brandId.present) {
      map['brand_id'] = Variable<int>(brandId.value);
    }
    if (brand.present) {
      map['brand'] = Variable<String>(brand.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<int>(categoryId.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (priceKurus.present) {
      map['price_kurus'] = Variable<int>(priceKurus.value);
    }
    if (priceSource.present) {
      map['price_source'] = Variable<String>(priceSource.value);
    }
    if (basePriceKurus.present) {
      map['base_price_kurus'] = Variable<int>(basePriceKurus.value);
    }
    if (vatRate.present) {
      map['vat_rate'] = Variable<int>(vatRate.value);
    }
    if (unitsPerCase.present) {
      map['units_per_case'] = Variable<int>(unitsPerCase.value);
    }
    if (imageUrl.present) {
      map['image_url'] = Variable<String>(imageUrl.value);
    }
    if (thumbnailUrl.present) {
      map['thumbnail_url'] = Variable<String>(thumbnailUrl.value);
    }
    if (nameSearch.present) {
      map['name_search'] = Variable<String>(nameSearch.value);
    }
    if (brandSearch.present) {
      map['brand_search'] = Variable<String>(brandSearch.value);
    }
    if (nameOrder.present) {
      map['name_order'] = Variable<int>(nameOrder.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OfflineProductsCompanion(')
          ..write('barcode: $barcode, ')
          ..write('name: $name, ')
          ..write('brandId: $brandId, ')
          ..write('brand: $brand, ')
          ..write('categoryId: $categoryId, ')
          ..write('category: $category, ')
          ..write('priceKurus: $priceKurus, ')
          ..write('priceSource: $priceSource, ')
          ..write('basePriceKurus: $basePriceKurus, ')
          ..write('vatRate: $vatRate, ')
          ..write('unitsPerCase: $unitsPerCase, ')
          ..write('imageUrl: $imageUrl, ')
          ..write('thumbnailUrl: $thumbnailUrl, ')
          ..write('nameSearch: $nameSearch, ')
          ..write('brandSearch: $brandSearch, ')
          ..write('nameOrder: $nameOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OfflineBrandsTable extends OfflineBrands
    with TableInfo<$OfflineBrandsTable, OfflineBrandRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OfflineBrandsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _positionMeta =
      const VerificationMeta('position');
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
      'position', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [id, name, position];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'offline_brands';
  @override
  VerificationContext validateIntegrity(Insertable<OfflineBrandRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('position')) {
      context.handle(_positionMeta,
          position.isAcceptableOrUnknown(data['position']!, _positionMeta));
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OfflineBrandRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OfflineBrandRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      position: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}position'])!,
    );
  }

  @override
  $OfflineBrandsTable createAlias(String alias) {
    return $OfflineBrandsTable(attachedDatabase, alias);
  }
}

class OfflineBrandRow extends DataClass implements Insertable<OfflineBrandRow> {
  final int id;
  final String name;

  /// Sunucudaki siralama.
  final int position;
  const OfflineBrandRow(
      {required this.id, required this.name, required this.position});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['position'] = Variable<int>(position);
    return map;
  }

  OfflineBrandsCompanion toCompanion(bool nullToAbsent) {
    return OfflineBrandsCompanion(
      id: Value(id),
      name: Value(name),
      position: Value(position),
    );
  }

  factory OfflineBrandRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OfflineBrandRow(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      position: serializer.fromJson<int>(json['position']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'position': serializer.toJson<int>(position),
    };
  }

  OfflineBrandRow copyWith({int? id, String? name, int? position}) =>
      OfflineBrandRow(
        id: id ?? this.id,
        name: name ?? this.name,
        position: position ?? this.position,
      );
  OfflineBrandRow copyWithCompanion(OfflineBrandsCompanion data) {
    return OfflineBrandRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      position: data.position.present ? data.position.value : this.position,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OfflineBrandRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, position);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OfflineBrandRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.position == this.position);
}

class OfflineBrandsCompanion extends UpdateCompanion<OfflineBrandRow> {
  final Value<int> id;
  final Value<String> name;
  final Value<int> position;
  const OfflineBrandsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.position = const Value.absent(),
  });
  OfflineBrandsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    required int position,
  })  : name = Value(name),
        position = Value(position);
  static Insertable<OfflineBrandRow> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<int>? position,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (position != null) 'position': position,
    });
  }

  OfflineBrandsCompanion copyWith(
      {Value<int>? id, Value<String>? name, Value<int>? position}) {
    return OfflineBrandsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      position: position ?? this.position,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OfflineBrandsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }
}

class $OfflineCategoriesTable extends OfflineCategories
    with TableInfo<$OfflineCategoriesTable, OfflineCategoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OfflineCategoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _parentIdMeta =
      const VerificationMeta('parentId');
  @override
  late final GeneratedColumn<int> parentId = GeneratedColumn<int>(
      'parent_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _sortOrderMeta =
      const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
      'sort_order', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _positionMeta =
      const VerificationMeta('position');
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
      'position', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, name, parentId, sortOrder, position];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'offline_categories';
  @override
  VerificationContext validateIntegrity(Insertable<OfflineCategoryRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('parent_id')) {
      context.handle(_parentIdMeta,
          parentId.isAcceptableOrUnknown(data['parent_id']!, _parentIdMeta));
    }
    if (data.containsKey('sort_order')) {
      context.handle(_sortOrderMeta,
          sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta));
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('position')) {
      context.handle(_positionMeta,
          position.isAcceptableOrUnknown(data['position']!, _positionMeta));
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OfflineCategoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OfflineCategoryRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      parentId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}parent_id']),
      sortOrder: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}sort_order'])!,
      position: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}position'])!,
    );
  }

  @override
  $OfflineCategoriesTable createAlias(String alias) {
    return $OfflineCategoriesTable(attachedDatabase, alias);
  }
}

class OfflineCategoryRow extends DataClass
    implements Insertable<OfflineCategoryRow> {
  final int id;
  final String name;
  final int? parentId;
  final int sortOrder;
  final int position;
  const OfflineCategoryRow(
      {required this.id,
      required this.name,
      this.parentId,
      required this.sortOrder,
      required this.position});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || parentId != null) {
      map['parent_id'] = Variable<int>(parentId);
    }
    map['sort_order'] = Variable<int>(sortOrder);
    map['position'] = Variable<int>(position);
    return map;
  }

  OfflineCategoriesCompanion toCompanion(bool nullToAbsent) {
    return OfflineCategoriesCompanion(
      id: Value(id),
      name: Value(name),
      parentId: parentId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentId),
      sortOrder: Value(sortOrder),
      position: Value(position),
    );
  }

  factory OfflineCategoryRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OfflineCategoryRow(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      parentId: serializer.fromJson<int?>(json['parentId']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      position: serializer.fromJson<int>(json['position']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'parentId': serializer.toJson<int?>(parentId),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'position': serializer.toJson<int>(position),
    };
  }

  OfflineCategoryRow copyWith(
          {int? id,
          String? name,
          Value<int?> parentId = const Value.absent(),
          int? sortOrder,
          int? position}) =>
      OfflineCategoryRow(
        id: id ?? this.id,
        name: name ?? this.name,
        parentId: parentId.present ? parentId.value : this.parentId,
        sortOrder: sortOrder ?? this.sortOrder,
        position: position ?? this.position,
      );
  OfflineCategoryRow copyWithCompanion(OfflineCategoriesCompanion data) {
    return OfflineCategoryRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      parentId: data.parentId.present ? data.parentId.value : this.parentId,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      position: data.position.present ? data.position.value : this.position,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OfflineCategoryRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('parentId: $parentId, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, parentId, sortOrder, position);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OfflineCategoryRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.parentId == this.parentId &&
          other.sortOrder == this.sortOrder &&
          other.position == this.position);
}

class OfflineCategoriesCompanion extends UpdateCompanion<OfflineCategoryRow> {
  final Value<int> id;
  final Value<String> name;
  final Value<int?> parentId;
  final Value<int> sortOrder;
  final Value<int> position;
  const OfflineCategoriesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.parentId = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.position = const Value.absent(),
  });
  OfflineCategoriesCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.parentId = const Value.absent(),
    required int sortOrder,
    required int position,
  })  : name = Value(name),
        sortOrder = Value(sortOrder),
        position = Value(position);
  static Insertable<OfflineCategoryRow> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<int>? parentId,
    Expression<int>? sortOrder,
    Expression<int>? position,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (parentId != null) 'parent_id': parentId,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (position != null) 'position': position,
    });
  }

  OfflineCategoriesCompanion copyWith(
      {Value<int>? id,
      Value<String>? name,
      Value<int?>? parentId,
      Value<int>? sortOrder,
      Value<int>? position}) {
    return OfflineCategoriesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      parentId: parentId ?? this.parentId,
      sortOrder: sortOrder ?? this.sortOrder,
      position: position ?? this.position,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (parentId.present) {
      map['parent_id'] = Variable<int>(parentId.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OfflineCategoriesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('parentId: $parentId, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }
}

class $OfflineCustomersTable extends OfflineCustomers
    with TableInfo<$OfflineCustomersTable, OfflineCustomerRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OfflineCustomersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
      'code', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _cityMeta = const VerificationMeta('city');
  @override
  late final GeneratedColumn<String> city = GeneratedColumn<String>(
      'city', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _positionMeta =
      const VerificationMeta('position');
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
      'position', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [id, code, name, city, position];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'offline_customers';
  @override
  VerificationContext validateIntegrity(Insertable<OfflineCustomerRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('code')) {
      context.handle(
          _codeMeta, code.isAcceptableOrUnknown(data['code']!, _codeMeta));
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('city')) {
      context.handle(
          _cityMeta, city.isAcceptableOrUnknown(data['city']!, _cityMeta));
    }
    if (data.containsKey('position')) {
      context.handle(_positionMeta,
          position.isAcceptableOrUnknown(data['position']!, _positionMeta));
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OfflineCustomerRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OfflineCustomerRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      code: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}code'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      city: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}city']),
      position: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}position'])!,
    );
  }

  @override
  $OfflineCustomersTable createAlias(String alias) {
    return $OfflineCustomersTable(attachedDatabase, alias);
  }
}

class OfflineCustomerRow extends DataClass
    implements Insertable<OfflineCustomerRow> {
  final String id;
  final String code;
  final String name;
  final String? city;
  final int position;
  const OfflineCustomerRow(
      {required this.id,
      required this.code,
      required this.name,
      this.city,
      required this.position});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['code'] = Variable<String>(code);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || city != null) {
      map['city'] = Variable<String>(city);
    }
    map['position'] = Variable<int>(position);
    return map;
  }

  OfflineCustomersCompanion toCompanion(bool nullToAbsent) {
    return OfflineCustomersCompanion(
      id: Value(id),
      code: Value(code),
      name: Value(name),
      city: city == null && nullToAbsent ? const Value.absent() : Value(city),
      position: Value(position),
    );
  }

  factory OfflineCustomerRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OfflineCustomerRow(
      id: serializer.fromJson<String>(json['id']),
      code: serializer.fromJson<String>(json['code']),
      name: serializer.fromJson<String>(json['name']),
      city: serializer.fromJson<String?>(json['city']),
      position: serializer.fromJson<int>(json['position']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'code': serializer.toJson<String>(code),
      'name': serializer.toJson<String>(name),
      'city': serializer.toJson<String?>(city),
      'position': serializer.toJson<int>(position),
    };
  }

  OfflineCustomerRow copyWith(
          {String? id,
          String? code,
          String? name,
          Value<String?> city = const Value.absent(),
          int? position}) =>
      OfflineCustomerRow(
        id: id ?? this.id,
        code: code ?? this.code,
        name: name ?? this.name,
        city: city.present ? city.value : this.city,
        position: position ?? this.position,
      );
  OfflineCustomerRow copyWithCompanion(OfflineCustomersCompanion data) {
    return OfflineCustomerRow(
      id: data.id.present ? data.id.value : this.id,
      code: data.code.present ? data.code.value : this.code,
      name: data.name.present ? data.name.value : this.name,
      city: data.city.present ? data.city.value : this.city,
      position: data.position.present ? data.position.value : this.position,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OfflineCustomerRow(')
          ..write('id: $id, ')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('city: $city, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, code, name, city, position);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OfflineCustomerRow &&
          other.id == this.id &&
          other.code == this.code &&
          other.name == this.name &&
          other.city == this.city &&
          other.position == this.position);
}

class OfflineCustomersCompanion extends UpdateCompanion<OfflineCustomerRow> {
  final Value<String> id;
  final Value<String> code;
  final Value<String> name;
  final Value<String?> city;
  final Value<int> position;
  final Value<int> rowid;
  const OfflineCustomersCompanion({
    this.id = const Value.absent(),
    this.code = const Value.absent(),
    this.name = const Value.absent(),
    this.city = const Value.absent(),
    this.position = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OfflineCustomersCompanion.insert({
    required String id,
    required String code,
    required String name,
    this.city = const Value.absent(),
    required int position,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        code = Value(code),
        name = Value(name),
        position = Value(position);
  static Insertable<OfflineCustomerRow> custom({
    Expression<String>? id,
    Expression<String>? code,
    Expression<String>? name,
    Expression<String>? city,
    Expression<int>? position,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (code != null) 'code': code,
      if (name != null) 'name': name,
      if (city != null) 'city': city,
      if (position != null) 'position': position,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OfflineCustomersCompanion copyWith(
      {Value<String>? id,
      Value<String>? code,
      Value<String>? name,
      Value<String?>? city,
      Value<int>? position,
      Value<int>? rowid}) {
    return OfflineCustomersCompanion(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      city: city ?? this.city,
      position: position ?? this.position,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (city.present) {
      map['city'] = Variable<String>(city.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OfflineCustomersCompanion(')
          ..write('id: $id, ')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('city: $city, ')
          ..write('position: $position, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OfflineCustomerPricesTable extends OfflineCustomerPrices
    with TableInfo<$OfflineCustomerPricesTable, OfflineCustomerPriceRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OfflineCustomerPricesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _customerIdMeta =
      const VerificationMeta('customerId');
  @override
  late final GeneratedColumn<String> customerId = GeneratedColumn<String>(
      'customer_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _barcodeMeta =
      const VerificationMeta('barcode');
  @override
  late final GeneratedColumn<String> barcode = GeneratedColumn<String>(
      'barcode', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _priceKurusMeta =
      const VerificationMeta('priceKurus');
  @override
  late final GeneratedColumn<int> priceKurus = GeneratedColumn<int>(
      'price_kurus', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _priceSourceMeta =
      const VerificationMeta('priceSource');
  @override
  late final GeneratedColumn<String> priceSource = GeneratedColumn<String>(
      'price_source', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [customerId, barcode, priceKurus, priceSource];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'offline_customer_prices';
  @override
  VerificationContext validateIntegrity(
      Insertable<OfflineCustomerPriceRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('customer_id')) {
      context.handle(
          _customerIdMeta,
          customerId.isAcceptableOrUnknown(
              data['customer_id']!, _customerIdMeta));
    } else if (isInserting) {
      context.missing(_customerIdMeta);
    }
    if (data.containsKey('barcode')) {
      context.handle(_barcodeMeta,
          barcode.isAcceptableOrUnknown(data['barcode']!, _barcodeMeta));
    } else if (isInserting) {
      context.missing(_barcodeMeta);
    }
    if (data.containsKey('price_kurus')) {
      context.handle(
          _priceKurusMeta,
          priceKurus.isAcceptableOrUnknown(
              data['price_kurus']!, _priceKurusMeta));
    } else if (isInserting) {
      context.missing(_priceKurusMeta);
    }
    if (data.containsKey('price_source')) {
      context.handle(
          _priceSourceMeta,
          priceSource.isAcceptableOrUnknown(
              data['price_source']!, _priceSourceMeta));
    } else if (isInserting) {
      context.missing(_priceSourceMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {customerId, barcode};
  @override
  OfflineCustomerPriceRow map(Map<String, dynamic> data,
      {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OfflineCustomerPriceRow(
      customerId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}customer_id'])!,
      barcode: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}barcode'])!,
      priceKurus: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}price_kurus'])!,
      priceSource: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}price_source'])!,
    );
  }

  @override
  $OfflineCustomerPricesTable createAlias(String alias) {
    return $OfflineCustomerPricesTable(attachedDatabase, alias);
  }
}

class OfflineCustomerPriceRow extends DataClass
    implements Insertable<OfflineCustomerPriceRow> {
  final String customerId;
  final String barcode;
  final int priceKurus;
  final String priceSource;
  const OfflineCustomerPriceRow(
      {required this.customerId,
      required this.barcode,
      required this.priceKurus,
      required this.priceSource});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['customer_id'] = Variable<String>(customerId);
    map['barcode'] = Variable<String>(barcode);
    map['price_kurus'] = Variable<int>(priceKurus);
    map['price_source'] = Variable<String>(priceSource);
    return map;
  }

  OfflineCustomerPricesCompanion toCompanion(bool nullToAbsent) {
    return OfflineCustomerPricesCompanion(
      customerId: Value(customerId),
      barcode: Value(barcode),
      priceKurus: Value(priceKurus),
      priceSource: Value(priceSource),
    );
  }

  factory OfflineCustomerPriceRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OfflineCustomerPriceRow(
      customerId: serializer.fromJson<String>(json['customerId']),
      barcode: serializer.fromJson<String>(json['barcode']),
      priceKurus: serializer.fromJson<int>(json['priceKurus']),
      priceSource: serializer.fromJson<String>(json['priceSource']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'customerId': serializer.toJson<String>(customerId),
      'barcode': serializer.toJson<String>(barcode),
      'priceKurus': serializer.toJson<int>(priceKurus),
      'priceSource': serializer.toJson<String>(priceSource),
    };
  }

  OfflineCustomerPriceRow copyWith(
          {String? customerId,
          String? barcode,
          int? priceKurus,
          String? priceSource}) =>
      OfflineCustomerPriceRow(
        customerId: customerId ?? this.customerId,
        barcode: barcode ?? this.barcode,
        priceKurus: priceKurus ?? this.priceKurus,
        priceSource: priceSource ?? this.priceSource,
      );
  OfflineCustomerPriceRow copyWithCompanion(
      OfflineCustomerPricesCompanion data) {
    return OfflineCustomerPriceRow(
      customerId:
          data.customerId.present ? data.customerId.value : this.customerId,
      barcode: data.barcode.present ? data.barcode.value : this.barcode,
      priceKurus:
          data.priceKurus.present ? data.priceKurus.value : this.priceKurus,
      priceSource:
          data.priceSource.present ? data.priceSource.value : this.priceSource,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OfflineCustomerPriceRow(')
          ..write('customerId: $customerId, ')
          ..write('barcode: $barcode, ')
          ..write('priceKurus: $priceKurus, ')
          ..write('priceSource: $priceSource')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(customerId, barcode, priceKurus, priceSource);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OfflineCustomerPriceRow &&
          other.customerId == this.customerId &&
          other.barcode == this.barcode &&
          other.priceKurus == this.priceKurus &&
          other.priceSource == this.priceSource);
}

class OfflineCustomerPricesCompanion
    extends UpdateCompanion<OfflineCustomerPriceRow> {
  final Value<String> customerId;
  final Value<String> barcode;
  final Value<int> priceKurus;
  final Value<String> priceSource;
  final Value<int> rowid;
  const OfflineCustomerPricesCompanion({
    this.customerId = const Value.absent(),
    this.barcode = const Value.absent(),
    this.priceKurus = const Value.absent(),
    this.priceSource = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OfflineCustomerPricesCompanion.insert({
    required String customerId,
    required String barcode,
    required int priceKurus,
    required String priceSource,
    this.rowid = const Value.absent(),
  })  : customerId = Value(customerId),
        barcode = Value(barcode),
        priceKurus = Value(priceKurus),
        priceSource = Value(priceSource);
  static Insertable<OfflineCustomerPriceRow> custom({
    Expression<String>? customerId,
    Expression<String>? barcode,
    Expression<int>? priceKurus,
    Expression<String>? priceSource,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (customerId != null) 'customer_id': customerId,
      if (barcode != null) 'barcode': barcode,
      if (priceKurus != null) 'price_kurus': priceKurus,
      if (priceSource != null) 'price_source': priceSource,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OfflineCustomerPricesCompanion copyWith(
      {Value<String>? customerId,
      Value<String>? barcode,
      Value<int>? priceKurus,
      Value<String>? priceSource,
      Value<int>? rowid}) {
    return OfflineCustomerPricesCompanion(
      customerId: customerId ?? this.customerId,
      barcode: barcode ?? this.barcode,
      priceKurus: priceKurus ?? this.priceKurus,
      priceSource: priceSource ?? this.priceSource,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (customerId.present) {
      map['customer_id'] = Variable<String>(customerId.value);
    }
    if (barcode.present) {
      map['barcode'] = Variable<String>(barcode.value);
    }
    if (priceKurus.present) {
      map['price_kurus'] = Variable<int>(priceKurus.value);
    }
    if (priceSource.present) {
      map['price_source'] = Variable<String>(priceSource.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OfflineCustomerPricesCompanion(')
          ..write('customerId: $customerId, ')
          ..write('barcode: $barcode, ')
          ..write('priceKurus: $priceKurus, ')
          ..write('priceSource: $priceSource, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OfflineSyncTable extends OfflineSync
    with TableInfo<$OfflineSyncTable, OfflineSyncRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OfflineSyncTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<int> userId = GeneratedColumn<int>(
      'user_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _syncedAtMeta =
      const VerificationMeta('syncedAt');
  @override
  late final GeneratedColumn<DateTime> syncedAt = GeneratedColumn<DateTime>(
      'synced_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [id, userId, syncedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'offline_sync';
  @override
  VerificationContext validateIntegrity(Insertable<OfflineSyncRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('user_id')) {
      context.handle(_userIdMeta,
          userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta));
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('synced_at')) {
      context.handle(_syncedAtMeta,
          syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta));
    } else if (isInserting) {
      context.missing(_syncedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OfflineSyncRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OfflineSyncRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      userId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}user_id'])!,
      syncedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}synced_at'])!,
    );
  }

  @override
  $OfflineSyncTable createAlias(String alias) {
    return $OfflineSyncTable(attachedDatabase, alias);
  }
}

class OfflineSyncRow extends DataClass implements Insertable<OfflineSyncRow> {
  final int id;
  final int userId;
  final DateTime syncedAt;
  const OfflineSyncRow(
      {required this.id, required this.userId, required this.syncedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['user_id'] = Variable<int>(userId);
    map['synced_at'] = Variable<DateTime>(syncedAt);
    return map;
  }

  OfflineSyncCompanion toCompanion(bool nullToAbsent) {
    return OfflineSyncCompanion(
      id: Value(id),
      userId: Value(userId),
      syncedAt: Value(syncedAt),
    );
  }

  factory OfflineSyncRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OfflineSyncRow(
      id: serializer.fromJson<int>(json['id']),
      userId: serializer.fromJson<int>(json['userId']),
      syncedAt: serializer.fromJson<DateTime>(json['syncedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'userId': serializer.toJson<int>(userId),
      'syncedAt': serializer.toJson<DateTime>(syncedAt),
    };
  }

  OfflineSyncRow copyWith({int? id, int? userId, DateTime? syncedAt}) =>
      OfflineSyncRow(
        id: id ?? this.id,
        userId: userId ?? this.userId,
        syncedAt: syncedAt ?? this.syncedAt,
      );
  OfflineSyncRow copyWithCompanion(OfflineSyncCompanion data) {
    return OfflineSyncRow(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OfflineSyncRow(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('syncedAt: $syncedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, userId, syncedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OfflineSyncRow &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.syncedAt == this.syncedAt);
}

class OfflineSyncCompanion extends UpdateCompanion<OfflineSyncRow> {
  final Value<int> id;
  final Value<int> userId;
  final Value<DateTime> syncedAt;
  const OfflineSyncCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.syncedAt = const Value.absent(),
  });
  OfflineSyncCompanion.insert({
    this.id = const Value.absent(),
    required int userId,
    required DateTime syncedAt,
  })  : userId = Value(userId),
        syncedAt = Value(syncedAt);
  static Insertable<OfflineSyncRow> custom({
    Expression<int>? id,
    Expression<int>? userId,
    Expression<DateTime>? syncedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (syncedAt != null) 'synced_at': syncedAt,
    });
  }

  OfflineSyncCompanion copyWith(
      {Value<int>? id, Value<int>? userId, Value<DateTime>? syncedAt}) {
    return OfflineSyncCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      syncedAt: syncedAt ?? this.syncedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<int>(userId.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<DateTime>(syncedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OfflineSyncCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('syncedAt: $syncedAt')
          ..write(')'))
        .toString();
  }
}

class $PendingOrdersTable extends PendingOrders
    with TableInfo<$PendingOrdersTable, PendingOrderRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PendingOrdersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idempotencyKeyMeta =
      const VerificationMeta('idempotencyKey');
  @override
  late final GeneratedColumn<String> idempotencyKey = GeneratedColumn<String>(
      'idempotency_key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<int> userId = GeneratedColumn<int>(
      'user_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _customerIdMeta =
      const VerificationMeta('customerId');
  @override
  late final GeneratedColumn<String> customerId = GeneratedColumn<String>(
      'customer_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _customerNameMeta =
      const VerificationMeta('customerName');
  @override
  late final GeneratedColumn<String> customerName = GeneratedColumn<String>(
      'customer_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
      'note', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _expectedTotalKurusMeta =
      const VerificationMeta('expectedTotalKurus');
  @override
  late final GeneratedColumn<int> expectedTotalKurus = GeneratedColumn<int>(
      'expected_total_kurus', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _messageMeta =
      const VerificationMeta('message');
  @override
  late final GeneratedColumn<String> message = GeneratedColumn<String>(
      'message', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _serverTotalKurusMeta =
      const VerificationMeta('serverTotalKurus');
  @override
  late final GeneratedColumn<int> serverTotalKurus = GeneratedColumn<int>(
      'server_total_kurus', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _maybeSentMeta =
      const VerificationMeta('maybeSent');
  @override
  late final GeneratedColumn<bool> maybeSent = GeneratedColumn<bool>(
      'maybe_sent', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("maybe_sent" IN (0, 1))'));
  @override
  List<GeneratedColumn> get $columns => [
        idempotencyKey,
        userId,
        customerId,
        customerName,
        note,
        createdAt,
        expectedTotalKurus,
        status,
        message,
        serverTotalKurus,
        maybeSent
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pending_orders';
  @override
  VerificationContext validateIntegrity(Insertable<PendingOrderRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('idempotency_key')) {
      context.handle(
          _idempotencyKeyMeta,
          idempotencyKey.isAcceptableOrUnknown(
              data['idempotency_key']!, _idempotencyKeyMeta));
    } else if (isInserting) {
      context.missing(_idempotencyKeyMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(_userIdMeta,
          userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta));
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('customer_id')) {
      context.handle(
          _customerIdMeta,
          customerId.isAcceptableOrUnknown(
              data['customer_id']!, _customerIdMeta));
    } else if (isInserting) {
      context.missing(_customerIdMeta);
    }
    if (data.containsKey('customer_name')) {
      context.handle(
          _customerNameMeta,
          customerName.isAcceptableOrUnknown(
              data['customer_name']!, _customerNameMeta));
    } else if (isInserting) {
      context.missing(_customerNameMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
          _noteMeta, note.isAcceptableOrUnknown(data['note']!, _noteMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('expected_total_kurus')) {
      context.handle(
          _expectedTotalKurusMeta,
          expectedTotalKurus.isAcceptableOrUnknown(
              data['expected_total_kurus']!, _expectedTotalKurusMeta));
    } else if (isInserting) {
      context.missing(_expectedTotalKurusMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('message')) {
      context.handle(_messageMeta,
          message.isAcceptableOrUnknown(data['message']!, _messageMeta));
    }
    if (data.containsKey('server_total_kurus')) {
      context.handle(
          _serverTotalKurusMeta,
          serverTotalKurus.isAcceptableOrUnknown(
              data['server_total_kurus']!, _serverTotalKurusMeta));
    }
    if (data.containsKey('maybe_sent')) {
      context.handle(_maybeSentMeta,
          maybeSent.isAcceptableOrUnknown(data['maybe_sent']!, _maybeSentMeta));
    } else if (isInserting) {
      context.missing(_maybeSentMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {idempotencyKey};
  @override
  PendingOrderRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PendingOrderRow(
      idempotencyKey: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}idempotency_key'])!,
      userId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}user_id'])!,
      customerId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}customer_id'])!,
      customerName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}customer_name'])!,
      note: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}note']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      expectedTotalKurus: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}expected_total_kurus'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      message: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}message']),
      serverTotalKurus: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}server_total_kurus']),
      maybeSent: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}maybe_sent'])!,
    );
  }

  @override
  $PendingOrdersTable createAlias(String alias) {
    return $PendingOrdersTable(attachedDatabase, alias);
  }
}

class PendingOrderRow extends DataClass implements Insertable<PendingOrderRow> {
  final String idempotencyKey;
  final int userId;
  final String customerId;
  final String customerName;
  final String? note;
  final DateTime createdAt;

  /// Kullanicinin gorup onayladigi KDV dahil toplam.
  final int expectedTotalKurus;
  final String status;
  final String? message;

  /// Fiyat degistiyse sunucunun hesapladigi yeni toplam.
  final int? serverTotalKurus;

  /// Istek gitti ama yanit alinamadi: siparis sunucuda acilmis olabilir.
  final bool maybeSent;
  const PendingOrderRow(
      {required this.idempotencyKey,
      required this.userId,
      required this.customerId,
      required this.customerName,
      this.note,
      required this.createdAt,
      required this.expectedTotalKurus,
      required this.status,
      this.message,
      this.serverTotalKurus,
      required this.maybeSent});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['idempotency_key'] = Variable<String>(idempotencyKey);
    map['user_id'] = Variable<int>(userId);
    map['customer_id'] = Variable<String>(customerId);
    map['customer_name'] = Variable<String>(customerName);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['expected_total_kurus'] = Variable<int>(expectedTotalKurus);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || message != null) {
      map['message'] = Variable<String>(message);
    }
    if (!nullToAbsent || serverTotalKurus != null) {
      map['server_total_kurus'] = Variable<int>(serverTotalKurus);
    }
    map['maybe_sent'] = Variable<bool>(maybeSent);
    return map;
  }

  PendingOrdersCompanion toCompanion(bool nullToAbsent) {
    return PendingOrdersCompanion(
      idempotencyKey: Value(idempotencyKey),
      userId: Value(userId),
      customerId: Value(customerId),
      customerName: Value(customerName),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      createdAt: Value(createdAt),
      expectedTotalKurus: Value(expectedTotalKurus),
      status: Value(status),
      message: message == null && nullToAbsent
          ? const Value.absent()
          : Value(message),
      serverTotalKurus: serverTotalKurus == null && nullToAbsent
          ? const Value.absent()
          : Value(serverTotalKurus),
      maybeSent: Value(maybeSent),
    );
  }

  factory PendingOrderRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PendingOrderRow(
      idempotencyKey: serializer.fromJson<String>(json['idempotencyKey']),
      userId: serializer.fromJson<int>(json['userId']),
      customerId: serializer.fromJson<String>(json['customerId']),
      customerName: serializer.fromJson<String>(json['customerName']),
      note: serializer.fromJson<String?>(json['note']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      expectedTotalKurus: serializer.fromJson<int>(json['expectedTotalKurus']),
      status: serializer.fromJson<String>(json['status']),
      message: serializer.fromJson<String?>(json['message']),
      serverTotalKurus: serializer.fromJson<int?>(json['serverTotalKurus']),
      maybeSent: serializer.fromJson<bool>(json['maybeSent']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'idempotencyKey': serializer.toJson<String>(idempotencyKey),
      'userId': serializer.toJson<int>(userId),
      'customerId': serializer.toJson<String>(customerId),
      'customerName': serializer.toJson<String>(customerName),
      'note': serializer.toJson<String?>(note),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'expectedTotalKurus': serializer.toJson<int>(expectedTotalKurus),
      'status': serializer.toJson<String>(status),
      'message': serializer.toJson<String?>(message),
      'serverTotalKurus': serializer.toJson<int?>(serverTotalKurus),
      'maybeSent': serializer.toJson<bool>(maybeSent),
    };
  }

  PendingOrderRow copyWith(
          {String? idempotencyKey,
          int? userId,
          String? customerId,
          String? customerName,
          Value<String?> note = const Value.absent(),
          DateTime? createdAt,
          int? expectedTotalKurus,
          String? status,
          Value<String?> message = const Value.absent(),
          Value<int?> serverTotalKurus = const Value.absent(),
          bool? maybeSent}) =>
      PendingOrderRow(
        idempotencyKey: idempotencyKey ?? this.idempotencyKey,
        userId: userId ?? this.userId,
        customerId: customerId ?? this.customerId,
        customerName: customerName ?? this.customerName,
        note: note.present ? note.value : this.note,
        createdAt: createdAt ?? this.createdAt,
        expectedTotalKurus: expectedTotalKurus ?? this.expectedTotalKurus,
        status: status ?? this.status,
        message: message.present ? message.value : this.message,
        serverTotalKurus: serverTotalKurus.present
            ? serverTotalKurus.value
            : this.serverTotalKurus,
        maybeSent: maybeSent ?? this.maybeSent,
      );
  PendingOrderRow copyWithCompanion(PendingOrdersCompanion data) {
    return PendingOrderRow(
      idempotencyKey: data.idempotencyKey.present
          ? data.idempotencyKey.value
          : this.idempotencyKey,
      userId: data.userId.present ? data.userId.value : this.userId,
      customerId:
          data.customerId.present ? data.customerId.value : this.customerId,
      customerName: data.customerName.present
          ? data.customerName.value
          : this.customerName,
      note: data.note.present ? data.note.value : this.note,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      expectedTotalKurus: data.expectedTotalKurus.present
          ? data.expectedTotalKurus.value
          : this.expectedTotalKurus,
      status: data.status.present ? data.status.value : this.status,
      message: data.message.present ? data.message.value : this.message,
      serverTotalKurus: data.serverTotalKurus.present
          ? data.serverTotalKurus.value
          : this.serverTotalKurus,
      maybeSent: data.maybeSent.present ? data.maybeSent.value : this.maybeSent,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PendingOrderRow(')
          ..write('idempotencyKey: $idempotencyKey, ')
          ..write('userId: $userId, ')
          ..write('customerId: $customerId, ')
          ..write('customerName: $customerName, ')
          ..write('note: $note, ')
          ..write('createdAt: $createdAt, ')
          ..write('expectedTotalKurus: $expectedTotalKurus, ')
          ..write('status: $status, ')
          ..write('message: $message, ')
          ..write('serverTotalKurus: $serverTotalKurus, ')
          ..write('maybeSent: $maybeSent')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      idempotencyKey,
      userId,
      customerId,
      customerName,
      note,
      createdAt,
      expectedTotalKurus,
      status,
      message,
      serverTotalKurus,
      maybeSent);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PendingOrderRow &&
          other.idempotencyKey == this.idempotencyKey &&
          other.userId == this.userId &&
          other.customerId == this.customerId &&
          other.customerName == this.customerName &&
          other.note == this.note &&
          other.createdAt == this.createdAt &&
          other.expectedTotalKurus == this.expectedTotalKurus &&
          other.status == this.status &&
          other.message == this.message &&
          other.serverTotalKurus == this.serverTotalKurus &&
          other.maybeSent == this.maybeSent);
}

class PendingOrdersCompanion extends UpdateCompanion<PendingOrderRow> {
  final Value<String> idempotencyKey;
  final Value<int> userId;
  final Value<String> customerId;
  final Value<String> customerName;
  final Value<String?> note;
  final Value<DateTime> createdAt;
  final Value<int> expectedTotalKurus;
  final Value<String> status;
  final Value<String?> message;
  final Value<int?> serverTotalKurus;
  final Value<bool> maybeSent;
  final Value<int> rowid;
  const PendingOrdersCompanion({
    this.idempotencyKey = const Value.absent(),
    this.userId = const Value.absent(),
    this.customerId = const Value.absent(),
    this.customerName = const Value.absent(),
    this.note = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.expectedTotalKurus = const Value.absent(),
    this.status = const Value.absent(),
    this.message = const Value.absent(),
    this.serverTotalKurus = const Value.absent(),
    this.maybeSent = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PendingOrdersCompanion.insert({
    required String idempotencyKey,
    required int userId,
    required String customerId,
    required String customerName,
    this.note = const Value.absent(),
    required DateTime createdAt,
    required int expectedTotalKurus,
    required String status,
    this.message = const Value.absent(),
    this.serverTotalKurus = const Value.absent(),
    required bool maybeSent,
    this.rowid = const Value.absent(),
  })  : idempotencyKey = Value(idempotencyKey),
        userId = Value(userId),
        customerId = Value(customerId),
        customerName = Value(customerName),
        createdAt = Value(createdAt),
        expectedTotalKurus = Value(expectedTotalKurus),
        status = Value(status),
        maybeSent = Value(maybeSent);
  static Insertable<PendingOrderRow> custom({
    Expression<String>? idempotencyKey,
    Expression<int>? userId,
    Expression<String>? customerId,
    Expression<String>? customerName,
    Expression<String>? note,
    Expression<DateTime>? createdAt,
    Expression<int>? expectedTotalKurus,
    Expression<String>? status,
    Expression<String>? message,
    Expression<int>? serverTotalKurus,
    Expression<bool>? maybeSent,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (idempotencyKey != null) 'idempotency_key': idempotencyKey,
      if (userId != null) 'user_id': userId,
      if (customerId != null) 'customer_id': customerId,
      if (customerName != null) 'customer_name': customerName,
      if (note != null) 'note': note,
      if (createdAt != null) 'created_at': createdAt,
      if (expectedTotalKurus != null)
        'expected_total_kurus': expectedTotalKurus,
      if (status != null) 'status': status,
      if (message != null) 'message': message,
      if (serverTotalKurus != null) 'server_total_kurus': serverTotalKurus,
      if (maybeSent != null) 'maybe_sent': maybeSent,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PendingOrdersCompanion copyWith(
      {Value<String>? idempotencyKey,
      Value<int>? userId,
      Value<String>? customerId,
      Value<String>? customerName,
      Value<String?>? note,
      Value<DateTime>? createdAt,
      Value<int>? expectedTotalKurus,
      Value<String>? status,
      Value<String?>? message,
      Value<int?>? serverTotalKurus,
      Value<bool>? maybeSent,
      Value<int>? rowid}) {
    return PendingOrdersCompanion(
      idempotencyKey: idempotencyKey ?? this.idempotencyKey,
      userId: userId ?? this.userId,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
      expectedTotalKurus: expectedTotalKurus ?? this.expectedTotalKurus,
      status: status ?? this.status,
      message: message ?? this.message,
      serverTotalKurus: serverTotalKurus ?? this.serverTotalKurus,
      maybeSent: maybeSent ?? this.maybeSent,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (idempotencyKey.present) {
      map['idempotency_key'] = Variable<String>(idempotencyKey.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<int>(userId.value);
    }
    if (customerId.present) {
      map['customer_id'] = Variable<String>(customerId.value);
    }
    if (customerName.present) {
      map['customer_name'] = Variable<String>(customerName.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (expectedTotalKurus.present) {
      map['expected_total_kurus'] = Variable<int>(expectedTotalKurus.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (message.present) {
      map['message'] = Variable<String>(message.value);
    }
    if (serverTotalKurus.present) {
      map['server_total_kurus'] = Variable<int>(serverTotalKurus.value);
    }
    if (maybeSent.present) {
      map['maybe_sent'] = Variable<bool>(maybeSent.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PendingOrdersCompanion(')
          ..write('idempotencyKey: $idempotencyKey, ')
          ..write('userId: $userId, ')
          ..write('customerId: $customerId, ')
          ..write('customerName: $customerName, ')
          ..write('note: $note, ')
          ..write('createdAt: $createdAt, ')
          ..write('expectedTotalKurus: $expectedTotalKurus, ')
          ..write('status: $status, ')
          ..write('message: $message, ')
          ..write('serverTotalKurus: $serverTotalKurus, ')
          ..write('maybeSent: $maybeSent, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PendingOrderLinesTable extends PendingOrderLines
    with TableInfo<$PendingOrderLinesTable, PendingOrderLineRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PendingOrderLinesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idempotencyKeyMeta =
      const VerificationMeta('idempotencyKey');
  @override
  late final GeneratedColumn<String> idempotencyKey = GeneratedColumn<String>(
      'idempotency_key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _positionMeta =
      const VerificationMeta('position');
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
      'position', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _barcodeMeta =
      const VerificationMeta('barcode');
  @override
  late final GeneratedColumn<String> barcode = GeneratedColumn<String>(
      'barcode', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _productNameMeta =
      const VerificationMeta('productName');
  @override
  late final GeneratedColumn<String> productName = GeneratedColumn<String>(
      'product_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _unitsPerCaseMeta =
      const VerificationMeta('unitsPerCase');
  @override
  late final GeneratedColumn<int> unitsPerCase = GeneratedColumn<int>(
      'units_per_case', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _quantityMeta =
      const VerificationMeta('quantity');
  @override
  late final GeneratedColumn<int> quantity = GeneratedColumn<int>(
      'quantity', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _unitPriceKurusMeta =
      const VerificationMeta('unitPriceKurus');
  @override
  late final GeneratedColumn<int> unitPriceKurus = GeneratedColumn<int>(
      'unit_price_kurus', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _vatRateMeta =
      const VerificationMeta('vatRate');
  @override
  late final GeneratedColumn<int> vatRate = GeneratedColumn<int>(
      'vat_rate', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        idempotencyKey,
        position,
        barcode,
        productName,
        unitsPerCase,
        quantity,
        unitPriceKurus,
        vatRate
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pending_order_lines';
  @override
  VerificationContext validateIntegrity(
      Insertable<PendingOrderLineRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('idempotency_key')) {
      context.handle(
          _idempotencyKeyMeta,
          idempotencyKey.isAcceptableOrUnknown(
              data['idempotency_key']!, _idempotencyKeyMeta));
    } else if (isInserting) {
      context.missing(_idempotencyKeyMeta);
    }
    if (data.containsKey('position')) {
      context.handle(_positionMeta,
          position.isAcceptableOrUnknown(data['position']!, _positionMeta));
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('barcode')) {
      context.handle(_barcodeMeta,
          barcode.isAcceptableOrUnknown(data['barcode']!, _barcodeMeta));
    } else if (isInserting) {
      context.missing(_barcodeMeta);
    }
    if (data.containsKey('product_name')) {
      context.handle(
          _productNameMeta,
          productName.isAcceptableOrUnknown(
              data['product_name']!, _productNameMeta));
    } else if (isInserting) {
      context.missing(_productNameMeta);
    }
    if (data.containsKey('units_per_case')) {
      context.handle(
          _unitsPerCaseMeta,
          unitsPerCase.isAcceptableOrUnknown(
              data['units_per_case']!, _unitsPerCaseMeta));
    } else if (isInserting) {
      context.missing(_unitsPerCaseMeta);
    }
    if (data.containsKey('quantity')) {
      context.handle(_quantityMeta,
          quantity.isAcceptableOrUnknown(data['quantity']!, _quantityMeta));
    } else if (isInserting) {
      context.missing(_quantityMeta);
    }
    if (data.containsKey('unit_price_kurus')) {
      context.handle(
          _unitPriceKurusMeta,
          unitPriceKurus.isAcceptableOrUnknown(
              data['unit_price_kurus']!, _unitPriceKurusMeta));
    } else if (isInserting) {
      context.missing(_unitPriceKurusMeta);
    }
    if (data.containsKey('vat_rate')) {
      context.handle(_vatRateMeta,
          vatRate.isAcceptableOrUnknown(data['vat_rate']!, _vatRateMeta));
    } else if (isInserting) {
      context.missing(_vatRateMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {idempotencyKey, position};
  @override
  PendingOrderLineRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PendingOrderLineRow(
      idempotencyKey: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}idempotency_key'])!,
      position: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}position'])!,
      barcode: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}barcode'])!,
      productName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}product_name'])!,
      unitsPerCase: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}units_per_case'])!,
      quantity: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}quantity'])!,
      unitPriceKurus: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}unit_price_kurus'])!,
      vatRate: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}vat_rate'])!,
    );
  }

  @override
  $PendingOrderLinesTable createAlias(String alias) {
    return $PendingOrderLinesTable(attachedDatabase, alias);
  }
}

class PendingOrderLineRow extends DataClass
    implements Insertable<PendingOrderLineRow> {
  final String idempotencyKey;
  final int position;
  final String barcode;
  final String productName;
  final int unitsPerCase;
  final int quantity;
  final int unitPriceKurus;
  final int vatRate;
  const PendingOrderLineRow(
      {required this.idempotencyKey,
      required this.position,
      required this.barcode,
      required this.productName,
      required this.unitsPerCase,
      required this.quantity,
      required this.unitPriceKurus,
      required this.vatRate});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['idempotency_key'] = Variable<String>(idempotencyKey);
    map['position'] = Variable<int>(position);
    map['barcode'] = Variable<String>(barcode);
    map['product_name'] = Variable<String>(productName);
    map['units_per_case'] = Variable<int>(unitsPerCase);
    map['quantity'] = Variable<int>(quantity);
    map['unit_price_kurus'] = Variable<int>(unitPriceKurus);
    map['vat_rate'] = Variable<int>(vatRate);
    return map;
  }

  PendingOrderLinesCompanion toCompanion(bool nullToAbsent) {
    return PendingOrderLinesCompanion(
      idempotencyKey: Value(idempotencyKey),
      position: Value(position),
      barcode: Value(barcode),
      productName: Value(productName),
      unitsPerCase: Value(unitsPerCase),
      quantity: Value(quantity),
      unitPriceKurus: Value(unitPriceKurus),
      vatRate: Value(vatRate),
    );
  }

  factory PendingOrderLineRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PendingOrderLineRow(
      idempotencyKey: serializer.fromJson<String>(json['idempotencyKey']),
      position: serializer.fromJson<int>(json['position']),
      barcode: serializer.fromJson<String>(json['barcode']),
      productName: serializer.fromJson<String>(json['productName']),
      unitsPerCase: serializer.fromJson<int>(json['unitsPerCase']),
      quantity: serializer.fromJson<int>(json['quantity']),
      unitPriceKurus: serializer.fromJson<int>(json['unitPriceKurus']),
      vatRate: serializer.fromJson<int>(json['vatRate']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'idempotencyKey': serializer.toJson<String>(idempotencyKey),
      'position': serializer.toJson<int>(position),
      'barcode': serializer.toJson<String>(barcode),
      'productName': serializer.toJson<String>(productName),
      'unitsPerCase': serializer.toJson<int>(unitsPerCase),
      'quantity': serializer.toJson<int>(quantity),
      'unitPriceKurus': serializer.toJson<int>(unitPriceKurus),
      'vatRate': serializer.toJson<int>(vatRate),
    };
  }

  PendingOrderLineRow copyWith(
          {String? idempotencyKey,
          int? position,
          String? barcode,
          String? productName,
          int? unitsPerCase,
          int? quantity,
          int? unitPriceKurus,
          int? vatRate}) =>
      PendingOrderLineRow(
        idempotencyKey: idempotencyKey ?? this.idempotencyKey,
        position: position ?? this.position,
        barcode: barcode ?? this.barcode,
        productName: productName ?? this.productName,
        unitsPerCase: unitsPerCase ?? this.unitsPerCase,
        quantity: quantity ?? this.quantity,
        unitPriceKurus: unitPriceKurus ?? this.unitPriceKurus,
        vatRate: vatRate ?? this.vatRate,
      );
  PendingOrderLineRow copyWithCompanion(PendingOrderLinesCompanion data) {
    return PendingOrderLineRow(
      idempotencyKey: data.idempotencyKey.present
          ? data.idempotencyKey.value
          : this.idempotencyKey,
      position: data.position.present ? data.position.value : this.position,
      barcode: data.barcode.present ? data.barcode.value : this.barcode,
      productName:
          data.productName.present ? data.productName.value : this.productName,
      unitsPerCase: data.unitsPerCase.present
          ? data.unitsPerCase.value
          : this.unitsPerCase,
      quantity: data.quantity.present ? data.quantity.value : this.quantity,
      unitPriceKurus: data.unitPriceKurus.present
          ? data.unitPriceKurus.value
          : this.unitPriceKurus,
      vatRate: data.vatRate.present ? data.vatRate.value : this.vatRate,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PendingOrderLineRow(')
          ..write('idempotencyKey: $idempotencyKey, ')
          ..write('position: $position, ')
          ..write('barcode: $barcode, ')
          ..write('productName: $productName, ')
          ..write('unitsPerCase: $unitsPerCase, ')
          ..write('quantity: $quantity, ')
          ..write('unitPriceKurus: $unitPriceKurus, ')
          ..write('vatRate: $vatRate')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(idempotencyKey, position, barcode,
      productName, unitsPerCase, quantity, unitPriceKurus, vatRate);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PendingOrderLineRow &&
          other.idempotencyKey == this.idempotencyKey &&
          other.position == this.position &&
          other.barcode == this.barcode &&
          other.productName == this.productName &&
          other.unitsPerCase == this.unitsPerCase &&
          other.quantity == this.quantity &&
          other.unitPriceKurus == this.unitPriceKurus &&
          other.vatRate == this.vatRate);
}

class PendingOrderLinesCompanion extends UpdateCompanion<PendingOrderLineRow> {
  final Value<String> idempotencyKey;
  final Value<int> position;
  final Value<String> barcode;
  final Value<String> productName;
  final Value<int> unitsPerCase;
  final Value<int> quantity;
  final Value<int> unitPriceKurus;
  final Value<int> vatRate;
  final Value<int> rowid;
  const PendingOrderLinesCompanion({
    this.idempotencyKey = const Value.absent(),
    this.position = const Value.absent(),
    this.barcode = const Value.absent(),
    this.productName = const Value.absent(),
    this.unitsPerCase = const Value.absent(),
    this.quantity = const Value.absent(),
    this.unitPriceKurus = const Value.absent(),
    this.vatRate = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PendingOrderLinesCompanion.insert({
    required String idempotencyKey,
    required int position,
    required String barcode,
    required String productName,
    required int unitsPerCase,
    required int quantity,
    required int unitPriceKurus,
    required int vatRate,
    this.rowid = const Value.absent(),
  })  : idempotencyKey = Value(idempotencyKey),
        position = Value(position),
        barcode = Value(barcode),
        productName = Value(productName),
        unitsPerCase = Value(unitsPerCase),
        quantity = Value(quantity),
        unitPriceKurus = Value(unitPriceKurus),
        vatRate = Value(vatRate);
  static Insertable<PendingOrderLineRow> custom({
    Expression<String>? idempotencyKey,
    Expression<int>? position,
    Expression<String>? barcode,
    Expression<String>? productName,
    Expression<int>? unitsPerCase,
    Expression<int>? quantity,
    Expression<int>? unitPriceKurus,
    Expression<int>? vatRate,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (idempotencyKey != null) 'idempotency_key': idempotencyKey,
      if (position != null) 'position': position,
      if (barcode != null) 'barcode': barcode,
      if (productName != null) 'product_name': productName,
      if (unitsPerCase != null) 'units_per_case': unitsPerCase,
      if (quantity != null) 'quantity': quantity,
      if (unitPriceKurus != null) 'unit_price_kurus': unitPriceKurus,
      if (vatRate != null) 'vat_rate': vatRate,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PendingOrderLinesCompanion copyWith(
      {Value<String>? idempotencyKey,
      Value<int>? position,
      Value<String>? barcode,
      Value<String>? productName,
      Value<int>? unitsPerCase,
      Value<int>? quantity,
      Value<int>? unitPriceKurus,
      Value<int>? vatRate,
      Value<int>? rowid}) {
    return PendingOrderLinesCompanion(
      idempotencyKey: idempotencyKey ?? this.idempotencyKey,
      position: position ?? this.position,
      barcode: barcode ?? this.barcode,
      productName: productName ?? this.productName,
      unitsPerCase: unitsPerCase ?? this.unitsPerCase,
      quantity: quantity ?? this.quantity,
      unitPriceKurus: unitPriceKurus ?? this.unitPriceKurus,
      vatRate: vatRate ?? this.vatRate,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (idempotencyKey.present) {
      map['idempotency_key'] = Variable<String>(idempotencyKey.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (barcode.present) {
      map['barcode'] = Variable<String>(barcode.value);
    }
    if (productName.present) {
      map['product_name'] = Variable<String>(productName.value);
    }
    if (unitsPerCase.present) {
      map['units_per_case'] = Variable<int>(unitsPerCase.value);
    }
    if (quantity.present) {
      map['quantity'] = Variable<int>(quantity.value);
    }
    if (unitPriceKurus.present) {
      map['unit_price_kurus'] = Variable<int>(unitPriceKurus.value);
    }
    if (vatRate.present) {
      map['vat_rate'] = Variable<int>(vatRate.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PendingOrderLinesCompanion(')
          ..write('idempotencyKey: $idempotencyKey, ')
          ..write('position: $position, ')
          ..write('barcode: $barcode, ')
          ..write('productName: $productName, ')
          ..write('unitsPerCase: $unitsPerCase, ')
          ..write('quantity: $quantity, ')
          ..write('unitPriceKurus: $unitPriceKurus, ')
          ..write('vatRate: $vatRate, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $OfflineProductsTable offlineProducts =
      $OfflineProductsTable(this);
  late final $OfflineBrandsTable offlineBrands = $OfflineBrandsTable(this);
  late final $OfflineCategoriesTable offlineCategories =
      $OfflineCategoriesTable(this);
  late final $OfflineCustomersTable offlineCustomers =
      $OfflineCustomersTable(this);
  late final $OfflineCustomerPricesTable offlineCustomerPrices =
      $OfflineCustomerPricesTable(this);
  late final $OfflineSyncTable offlineSync = $OfflineSyncTable(this);
  late final $PendingOrdersTable pendingOrders = $PendingOrdersTable(this);
  late final $PendingOrderLinesTable pendingOrderLines =
      $PendingOrderLinesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        offlineProducts,
        offlineBrands,
        offlineCategories,
        offlineCustomers,
        offlineCustomerPrices,
        offlineSync,
        pendingOrders,
        pendingOrderLines
      ];
}

typedef $$OfflineProductsTableCreateCompanionBuilder = OfflineProductsCompanion
    Function({
  required String barcode,
  required String name,
  required int brandId,
  required String brand,
  required int categoryId,
  required String category,
  required int priceKurus,
  required String priceSource,
  Value<int?> basePriceKurus,
  required int vatRate,
  Value<int?> unitsPerCase,
  Value<String?> imageUrl,
  Value<String?> thumbnailUrl,
  required String nameSearch,
  required String brandSearch,
  required int nameOrder,
  Value<int> rowid,
});
typedef $$OfflineProductsTableUpdateCompanionBuilder = OfflineProductsCompanion
    Function({
  Value<String> barcode,
  Value<String> name,
  Value<int> brandId,
  Value<String> brand,
  Value<int> categoryId,
  Value<String> category,
  Value<int> priceKurus,
  Value<String> priceSource,
  Value<int?> basePriceKurus,
  Value<int> vatRate,
  Value<int?> unitsPerCase,
  Value<String?> imageUrl,
  Value<String?> thumbnailUrl,
  Value<String> nameSearch,
  Value<String> brandSearch,
  Value<int> nameOrder,
  Value<int> rowid,
});

class $$OfflineProductsTableFilterComposer
    extends Composer<_$AppDatabase, $OfflineProductsTable> {
  $$OfflineProductsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get barcode => $composableBuilder(
      column: $table.barcode, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get brandId => $composableBuilder(
      column: $table.brandId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get brand => $composableBuilder(
      column: $table.brand, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get categoryId => $composableBuilder(
      column: $table.categoryId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get priceKurus => $composableBuilder(
      column: $table.priceKurus, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get priceSource => $composableBuilder(
      column: $table.priceSource, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get basePriceKurus => $composableBuilder(
      column: $table.basePriceKurus,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get vatRate => $composableBuilder(
      column: $table.vatRate, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get unitsPerCase => $composableBuilder(
      column: $table.unitsPerCase, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get imageUrl => $composableBuilder(
      column: $table.imageUrl, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get thumbnailUrl => $composableBuilder(
      column: $table.thumbnailUrl, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get nameSearch => $composableBuilder(
      column: $table.nameSearch, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get brandSearch => $composableBuilder(
      column: $table.brandSearch, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get nameOrder => $composableBuilder(
      column: $table.nameOrder, builder: (column) => ColumnFilters(column));
}

class $$OfflineProductsTableOrderingComposer
    extends Composer<_$AppDatabase, $OfflineProductsTable> {
  $$OfflineProductsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get barcode => $composableBuilder(
      column: $table.barcode, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get brandId => $composableBuilder(
      column: $table.brandId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get brand => $composableBuilder(
      column: $table.brand, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get categoryId => $composableBuilder(
      column: $table.categoryId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get priceKurus => $composableBuilder(
      column: $table.priceKurus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get priceSource => $composableBuilder(
      column: $table.priceSource, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get basePriceKurus => $composableBuilder(
      column: $table.basePriceKurus,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get vatRate => $composableBuilder(
      column: $table.vatRate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get unitsPerCase => $composableBuilder(
      column: $table.unitsPerCase,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get imageUrl => $composableBuilder(
      column: $table.imageUrl, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get thumbnailUrl => $composableBuilder(
      column: $table.thumbnailUrl,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get nameSearch => $composableBuilder(
      column: $table.nameSearch, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get brandSearch => $composableBuilder(
      column: $table.brandSearch, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get nameOrder => $composableBuilder(
      column: $table.nameOrder, builder: (column) => ColumnOrderings(column));
}

class $$OfflineProductsTableAnnotationComposer
    extends Composer<_$AppDatabase, $OfflineProductsTable> {
  $$OfflineProductsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get barcode =>
      $composableBuilder(column: $table.barcode, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get brandId =>
      $composableBuilder(column: $table.brandId, builder: (column) => column);

  GeneratedColumn<String> get brand =>
      $composableBuilder(column: $table.brand, builder: (column) => column);

  GeneratedColumn<int> get categoryId => $composableBuilder(
      column: $table.categoryId, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<int> get priceKurus => $composableBuilder(
      column: $table.priceKurus, builder: (column) => column);

  GeneratedColumn<String> get priceSource => $composableBuilder(
      column: $table.priceSource, builder: (column) => column);

  GeneratedColumn<int> get basePriceKurus => $composableBuilder(
      column: $table.basePriceKurus, builder: (column) => column);

  GeneratedColumn<int> get vatRate =>
      $composableBuilder(column: $table.vatRate, builder: (column) => column);

  GeneratedColumn<int> get unitsPerCase => $composableBuilder(
      column: $table.unitsPerCase, builder: (column) => column);

  GeneratedColumn<String> get imageUrl =>
      $composableBuilder(column: $table.imageUrl, builder: (column) => column);

  GeneratedColumn<String> get thumbnailUrl => $composableBuilder(
      column: $table.thumbnailUrl, builder: (column) => column);

  GeneratedColumn<String> get nameSearch => $composableBuilder(
      column: $table.nameSearch, builder: (column) => column);

  GeneratedColumn<String> get brandSearch => $composableBuilder(
      column: $table.brandSearch, builder: (column) => column);

  GeneratedColumn<int> get nameOrder =>
      $composableBuilder(column: $table.nameOrder, builder: (column) => column);
}

class $$OfflineProductsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $OfflineProductsTable,
    OfflineProductRow,
    $$OfflineProductsTableFilterComposer,
    $$OfflineProductsTableOrderingComposer,
    $$OfflineProductsTableAnnotationComposer,
    $$OfflineProductsTableCreateCompanionBuilder,
    $$OfflineProductsTableUpdateCompanionBuilder,
    (
      OfflineProductRow,
      BaseReferences<_$AppDatabase, $OfflineProductsTable, OfflineProductRow>
    ),
    OfflineProductRow,
    PrefetchHooks Function()> {
  $$OfflineProductsTableTableManager(
      _$AppDatabase db, $OfflineProductsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OfflineProductsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OfflineProductsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OfflineProductsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> barcode = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<int> brandId = const Value.absent(),
            Value<String> brand = const Value.absent(),
            Value<int> categoryId = const Value.absent(),
            Value<String> category = const Value.absent(),
            Value<int> priceKurus = const Value.absent(),
            Value<String> priceSource = const Value.absent(),
            Value<int?> basePriceKurus = const Value.absent(),
            Value<int> vatRate = const Value.absent(),
            Value<int?> unitsPerCase = const Value.absent(),
            Value<String?> imageUrl = const Value.absent(),
            Value<String?> thumbnailUrl = const Value.absent(),
            Value<String> nameSearch = const Value.absent(),
            Value<String> brandSearch = const Value.absent(),
            Value<int> nameOrder = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              OfflineProductsCompanion(
            barcode: barcode,
            name: name,
            brandId: brandId,
            brand: brand,
            categoryId: categoryId,
            category: category,
            priceKurus: priceKurus,
            priceSource: priceSource,
            basePriceKurus: basePriceKurus,
            vatRate: vatRate,
            unitsPerCase: unitsPerCase,
            imageUrl: imageUrl,
            thumbnailUrl: thumbnailUrl,
            nameSearch: nameSearch,
            brandSearch: brandSearch,
            nameOrder: nameOrder,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String barcode,
            required String name,
            required int brandId,
            required String brand,
            required int categoryId,
            required String category,
            required int priceKurus,
            required String priceSource,
            Value<int?> basePriceKurus = const Value.absent(),
            required int vatRate,
            Value<int?> unitsPerCase = const Value.absent(),
            Value<String?> imageUrl = const Value.absent(),
            Value<String?> thumbnailUrl = const Value.absent(),
            required String nameSearch,
            required String brandSearch,
            required int nameOrder,
            Value<int> rowid = const Value.absent(),
          }) =>
              OfflineProductsCompanion.insert(
            barcode: barcode,
            name: name,
            brandId: brandId,
            brand: brand,
            categoryId: categoryId,
            category: category,
            priceKurus: priceKurus,
            priceSource: priceSource,
            basePriceKurus: basePriceKurus,
            vatRate: vatRate,
            unitsPerCase: unitsPerCase,
            imageUrl: imageUrl,
            thumbnailUrl: thumbnailUrl,
            nameSearch: nameSearch,
            brandSearch: brandSearch,
            nameOrder: nameOrder,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$OfflineProductsTable, OfflineProductRow>(
                        table),
                    BaseReferences<_$AppDatabase, $OfflineProductsTable,
                        OfflineProductRow>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$OfflineProductsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $OfflineProductsTable,
    OfflineProductRow,
    $$OfflineProductsTableFilterComposer,
    $$OfflineProductsTableOrderingComposer,
    $$OfflineProductsTableAnnotationComposer,
    $$OfflineProductsTableCreateCompanionBuilder,
    $$OfflineProductsTableUpdateCompanionBuilder,
    (
      OfflineProductRow,
      BaseReferences<_$AppDatabase, $OfflineProductsTable, OfflineProductRow>
    ),
    OfflineProductRow,
    PrefetchHooks Function()>;
typedef $$OfflineBrandsTableCreateCompanionBuilder = OfflineBrandsCompanion
    Function({
  Value<int> id,
  required String name,
  required int position,
});
typedef $$OfflineBrandsTableUpdateCompanionBuilder = OfflineBrandsCompanion
    Function({
  Value<int> id,
  Value<String> name,
  Value<int> position,
});

class $$OfflineBrandsTableFilterComposer
    extends Composer<_$AppDatabase, $OfflineBrandsTable> {
  $$OfflineBrandsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get position => $composableBuilder(
      column: $table.position, builder: (column) => ColumnFilters(column));
}

class $$OfflineBrandsTableOrderingComposer
    extends Composer<_$AppDatabase, $OfflineBrandsTable> {
  $$OfflineBrandsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get position => $composableBuilder(
      column: $table.position, builder: (column) => ColumnOrderings(column));
}

class $$OfflineBrandsTableAnnotationComposer
    extends Composer<_$AppDatabase, $OfflineBrandsTable> {
  $$OfflineBrandsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);
}

class $$OfflineBrandsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $OfflineBrandsTable,
    OfflineBrandRow,
    $$OfflineBrandsTableFilterComposer,
    $$OfflineBrandsTableOrderingComposer,
    $$OfflineBrandsTableAnnotationComposer,
    $$OfflineBrandsTableCreateCompanionBuilder,
    $$OfflineBrandsTableUpdateCompanionBuilder,
    (
      OfflineBrandRow,
      BaseReferences<_$AppDatabase, $OfflineBrandsTable, OfflineBrandRow>
    ),
    OfflineBrandRow,
    PrefetchHooks Function()> {
  $$OfflineBrandsTableTableManager(_$AppDatabase db, $OfflineBrandsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OfflineBrandsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OfflineBrandsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OfflineBrandsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<int> position = const Value.absent(),
          }) =>
              OfflineBrandsCompanion(
            id: id,
            name: name,
            position: position,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String name,
            required int position,
          }) =>
              OfflineBrandsCompanion.insert(
            id: id,
            name: name,
            position: position,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$OfflineBrandsTable, OfflineBrandRow>(table),
                    BaseReferences<_$AppDatabase, $OfflineBrandsTable,
                        OfflineBrandRow>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$OfflineBrandsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $OfflineBrandsTable,
    OfflineBrandRow,
    $$OfflineBrandsTableFilterComposer,
    $$OfflineBrandsTableOrderingComposer,
    $$OfflineBrandsTableAnnotationComposer,
    $$OfflineBrandsTableCreateCompanionBuilder,
    $$OfflineBrandsTableUpdateCompanionBuilder,
    (
      OfflineBrandRow,
      BaseReferences<_$AppDatabase, $OfflineBrandsTable, OfflineBrandRow>
    ),
    OfflineBrandRow,
    PrefetchHooks Function()>;
typedef $$OfflineCategoriesTableCreateCompanionBuilder
    = OfflineCategoriesCompanion Function({
  Value<int> id,
  required String name,
  Value<int?> parentId,
  required int sortOrder,
  required int position,
});
typedef $$OfflineCategoriesTableUpdateCompanionBuilder
    = OfflineCategoriesCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<int?> parentId,
  Value<int> sortOrder,
  Value<int> position,
});

class $$OfflineCategoriesTableFilterComposer
    extends Composer<_$AppDatabase, $OfflineCategoriesTable> {
  $$OfflineCategoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get parentId => $composableBuilder(
      column: $table.parentId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder => $composableBuilder(
      column: $table.sortOrder, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get position => $composableBuilder(
      column: $table.position, builder: (column) => ColumnFilters(column));
}

class $$OfflineCategoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $OfflineCategoriesTable> {
  $$OfflineCategoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get parentId => $composableBuilder(
      column: $table.parentId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder => $composableBuilder(
      column: $table.sortOrder, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get position => $composableBuilder(
      column: $table.position, builder: (column) => ColumnOrderings(column));
}

class $$OfflineCategoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $OfflineCategoriesTable> {
  $$OfflineCategoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get parentId =>
      $composableBuilder(column: $table.parentId, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);
}

class $$OfflineCategoriesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $OfflineCategoriesTable,
    OfflineCategoryRow,
    $$OfflineCategoriesTableFilterComposer,
    $$OfflineCategoriesTableOrderingComposer,
    $$OfflineCategoriesTableAnnotationComposer,
    $$OfflineCategoriesTableCreateCompanionBuilder,
    $$OfflineCategoriesTableUpdateCompanionBuilder,
    (
      OfflineCategoryRow,
      BaseReferences<_$AppDatabase, $OfflineCategoriesTable, OfflineCategoryRow>
    ),
    OfflineCategoryRow,
    PrefetchHooks Function()> {
  $$OfflineCategoriesTableTableManager(
      _$AppDatabase db, $OfflineCategoriesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OfflineCategoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OfflineCategoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OfflineCategoriesTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<int?> parentId = const Value.absent(),
            Value<int> sortOrder = const Value.absent(),
            Value<int> position = const Value.absent(),
          }) =>
              OfflineCategoriesCompanion(
            id: id,
            name: name,
            parentId: parentId,
            sortOrder: sortOrder,
            position: position,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String name,
            Value<int?> parentId = const Value.absent(),
            required int sortOrder,
            required int position,
          }) =>
              OfflineCategoriesCompanion.insert(
            id: id,
            name: name,
            parentId: parentId,
            sortOrder: sortOrder,
            position: position,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$OfflineCategoriesTable, OfflineCategoryRow>(
                        table),
                    BaseReferences<_$AppDatabase, $OfflineCategoriesTable,
                        OfflineCategoryRow>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$OfflineCategoriesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $OfflineCategoriesTable,
    OfflineCategoryRow,
    $$OfflineCategoriesTableFilterComposer,
    $$OfflineCategoriesTableOrderingComposer,
    $$OfflineCategoriesTableAnnotationComposer,
    $$OfflineCategoriesTableCreateCompanionBuilder,
    $$OfflineCategoriesTableUpdateCompanionBuilder,
    (
      OfflineCategoryRow,
      BaseReferences<_$AppDatabase, $OfflineCategoriesTable, OfflineCategoryRow>
    ),
    OfflineCategoryRow,
    PrefetchHooks Function()>;
typedef $$OfflineCustomersTableCreateCompanionBuilder
    = OfflineCustomersCompanion Function({
  required String id,
  required String code,
  required String name,
  Value<String?> city,
  required int position,
  Value<int> rowid,
});
typedef $$OfflineCustomersTableUpdateCompanionBuilder
    = OfflineCustomersCompanion Function({
  Value<String> id,
  Value<String> code,
  Value<String> name,
  Value<String?> city,
  Value<int> position,
  Value<int> rowid,
});

class $$OfflineCustomersTableFilterComposer
    extends Composer<_$AppDatabase, $OfflineCustomersTable> {
  $$OfflineCustomersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get code => $composableBuilder(
      column: $table.code, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get city => $composableBuilder(
      column: $table.city, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get position => $composableBuilder(
      column: $table.position, builder: (column) => ColumnFilters(column));
}

class $$OfflineCustomersTableOrderingComposer
    extends Composer<_$AppDatabase, $OfflineCustomersTable> {
  $$OfflineCustomersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get code => $composableBuilder(
      column: $table.code, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get city => $composableBuilder(
      column: $table.city, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get position => $composableBuilder(
      column: $table.position, builder: (column) => ColumnOrderings(column));
}

class $$OfflineCustomersTableAnnotationComposer
    extends Composer<_$AppDatabase, $OfflineCustomersTable> {
  $$OfflineCustomersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get city =>
      $composableBuilder(column: $table.city, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);
}

class $$OfflineCustomersTableTableManager extends RootTableManager<
    _$AppDatabase,
    $OfflineCustomersTable,
    OfflineCustomerRow,
    $$OfflineCustomersTableFilterComposer,
    $$OfflineCustomersTableOrderingComposer,
    $$OfflineCustomersTableAnnotationComposer,
    $$OfflineCustomersTableCreateCompanionBuilder,
    $$OfflineCustomersTableUpdateCompanionBuilder,
    (
      OfflineCustomerRow,
      BaseReferences<_$AppDatabase, $OfflineCustomersTable, OfflineCustomerRow>
    ),
    OfflineCustomerRow,
    PrefetchHooks Function()> {
  $$OfflineCustomersTableTableManager(
      _$AppDatabase db, $OfflineCustomersTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OfflineCustomersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OfflineCustomersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OfflineCustomersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> code = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String?> city = const Value.absent(),
            Value<int> position = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              OfflineCustomersCompanion(
            id: id,
            code: code,
            name: name,
            city: city,
            position: position,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String code,
            required String name,
            Value<String?> city = const Value.absent(),
            required int position,
            Value<int> rowid = const Value.absent(),
          }) =>
              OfflineCustomersCompanion.insert(
            id: id,
            code: code,
            name: name,
            city: city,
            position: position,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$OfflineCustomersTable, OfflineCustomerRow>(
                        table),
                    BaseReferences<_$AppDatabase, $OfflineCustomersTable,
                        OfflineCustomerRow>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$OfflineCustomersTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $OfflineCustomersTable,
    OfflineCustomerRow,
    $$OfflineCustomersTableFilterComposer,
    $$OfflineCustomersTableOrderingComposer,
    $$OfflineCustomersTableAnnotationComposer,
    $$OfflineCustomersTableCreateCompanionBuilder,
    $$OfflineCustomersTableUpdateCompanionBuilder,
    (
      OfflineCustomerRow,
      BaseReferences<_$AppDatabase, $OfflineCustomersTable, OfflineCustomerRow>
    ),
    OfflineCustomerRow,
    PrefetchHooks Function()>;
typedef $$OfflineCustomerPricesTableCreateCompanionBuilder
    = OfflineCustomerPricesCompanion Function({
  required String customerId,
  required String barcode,
  required int priceKurus,
  required String priceSource,
  Value<int> rowid,
});
typedef $$OfflineCustomerPricesTableUpdateCompanionBuilder
    = OfflineCustomerPricesCompanion Function({
  Value<String> customerId,
  Value<String> barcode,
  Value<int> priceKurus,
  Value<String> priceSource,
  Value<int> rowid,
});

class $$OfflineCustomerPricesTableFilterComposer
    extends Composer<_$AppDatabase, $OfflineCustomerPricesTable> {
  $$OfflineCustomerPricesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get customerId => $composableBuilder(
      column: $table.customerId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get barcode => $composableBuilder(
      column: $table.barcode, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get priceKurus => $composableBuilder(
      column: $table.priceKurus, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get priceSource => $composableBuilder(
      column: $table.priceSource, builder: (column) => ColumnFilters(column));
}

class $$OfflineCustomerPricesTableOrderingComposer
    extends Composer<_$AppDatabase, $OfflineCustomerPricesTable> {
  $$OfflineCustomerPricesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get customerId => $composableBuilder(
      column: $table.customerId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get barcode => $composableBuilder(
      column: $table.barcode, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get priceKurus => $composableBuilder(
      column: $table.priceKurus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get priceSource => $composableBuilder(
      column: $table.priceSource, builder: (column) => ColumnOrderings(column));
}

class $$OfflineCustomerPricesTableAnnotationComposer
    extends Composer<_$AppDatabase, $OfflineCustomerPricesTable> {
  $$OfflineCustomerPricesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get customerId => $composableBuilder(
      column: $table.customerId, builder: (column) => column);

  GeneratedColumn<String> get barcode =>
      $composableBuilder(column: $table.barcode, builder: (column) => column);

  GeneratedColumn<int> get priceKurus => $composableBuilder(
      column: $table.priceKurus, builder: (column) => column);

  GeneratedColumn<String> get priceSource => $composableBuilder(
      column: $table.priceSource, builder: (column) => column);
}

class $$OfflineCustomerPricesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $OfflineCustomerPricesTable,
    OfflineCustomerPriceRow,
    $$OfflineCustomerPricesTableFilterComposer,
    $$OfflineCustomerPricesTableOrderingComposer,
    $$OfflineCustomerPricesTableAnnotationComposer,
    $$OfflineCustomerPricesTableCreateCompanionBuilder,
    $$OfflineCustomerPricesTableUpdateCompanionBuilder,
    (
      OfflineCustomerPriceRow,
      BaseReferences<_$AppDatabase, $OfflineCustomerPricesTable,
          OfflineCustomerPriceRow>
    ),
    OfflineCustomerPriceRow,
    PrefetchHooks Function()> {
  $$OfflineCustomerPricesTableTableManager(
      _$AppDatabase db, $OfflineCustomerPricesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OfflineCustomerPricesTableFilterComposer(
                  $db: db, $table: table),
          createOrderingComposer: () =>
              $$OfflineCustomerPricesTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OfflineCustomerPricesTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> customerId = const Value.absent(),
            Value<String> barcode = const Value.absent(),
            Value<int> priceKurus = const Value.absent(),
            Value<String> priceSource = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              OfflineCustomerPricesCompanion(
            customerId: customerId,
            barcode: barcode,
            priceKurus: priceKurus,
            priceSource: priceSource,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String customerId,
            required String barcode,
            required int priceKurus,
            required String priceSource,
            Value<int> rowid = const Value.absent(),
          }) =>
              OfflineCustomerPricesCompanion.insert(
            customerId: customerId,
            barcode: barcode,
            priceKurus: priceKurus,
            priceSource: priceSource,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$OfflineCustomerPricesTable,
                        OfflineCustomerPriceRow>(table),
                    BaseReferences<_$AppDatabase, $OfflineCustomerPricesTable,
                        OfflineCustomerPriceRow>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$OfflineCustomerPricesTableProcessedTableManager
    = ProcessedTableManager<
        _$AppDatabase,
        $OfflineCustomerPricesTable,
        OfflineCustomerPriceRow,
        $$OfflineCustomerPricesTableFilterComposer,
        $$OfflineCustomerPricesTableOrderingComposer,
        $$OfflineCustomerPricesTableAnnotationComposer,
        $$OfflineCustomerPricesTableCreateCompanionBuilder,
        $$OfflineCustomerPricesTableUpdateCompanionBuilder,
        (
          OfflineCustomerPriceRow,
          BaseReferences<_$AppDatabase, $OfflineCustomerPricesTable,
              OfflineCustomerPriceRow>
        ),
        OfflineCustomerPriceRow,
        PrefetchHooks Function()>;
typedef $$OfflineSyncTableCreateCompanionBuilder = OfflineSyncCompanion
    Function({
  Value<int> id,
  required int userId,
  required DateTime syncedAt,
});
typedef $$OfflineSyncTableUpdateCompanionBuilder = OfflineSyncCompanion
    Function({
  Value<int> id,
  Value<int> userId,
  Value<DateTime> syncedAt,
});

class $$OfflineSyncTableFilterComposer
    extends Composer<_$AppDatabase, $OfflineSyncTable> {
  $$OfflineSyncTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get syncedAt => $composableBuilder(
      column: $table.syncedAt, builder: (column) => ColumnFilters(column));
}

class $$OfflineSyncTableOrderingComposer
    extends Composer<_$AppDatabase, $OfflineSyncTable> {
  $$OfflineSyncTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get syncedAt => $composableBuilder(
      column: $table.syncedAt, builder: (column) => ColumnOrderings(column));
}

class $$OfflineSyncTableAnnotationComposer
    extends Composer<_$AppDatabase, $OfflineSyncTable> {
  $$OfflineSyncTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);
}

class $$OfflineSyncTableTableManager extends RootTableManager<
    _$AppDatabase,
    $OfflineSyncTable,
    OfflineSyncRow,
    $$OfflineSyncTableFilterComposer,
    $$OfflineSyncTableOrderingComposer,
    $$OfflineSyncTableAnnotationComposer,
    $$OfflineSyncTableCreateCompanionBuilder,
    $$OfflineSyncTableUpdateCompanionBuilder,
    (
      OfflineSyncRow,
      BaseReferences<_$AppDatabase, $OfflineSyncTable, OfflineSyncRow>
    ),
    OfflineSyncRow,
    PrefetchHooks Function()> {
  $$OfflineSyncTableTableManager(_$AppDatabase db, $OfflineSyncTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OfflineSyncTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OfflineSyncTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OfflineSyncTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> userId = const Value.absent(),
            Value<DateTime> syncedAt = const Value.absent(),
          }) =>
              OfflineSyncCompanion(
            id: id,
            userId: userId,
            syncedAt: syncedAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int userId,
            required DateTime syncedAt,
          }) =>
              OfflineSyncCompanion.insert(
            id: id,
            userId: userId,
            syncedAt: syncedAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$OfflineSyncTable, OfflineSyncRow>(table),
                    BaseReferences<_$AppDatabase, $OfflineSyncTable,
                        OfflineSyncRow>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$OfflineSyncTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $OfflineSyncTable,
    OfflineSyncRow,
    $$OfflineSyncTableFilterComposer,
    $$OfflineSyncTableOrderingComposer,
    $$OfflineSyncTableAnnotationComposer,
    $$OfflineSyncTableCreateCompanionBuilder,
    $$OfflineSyncTableUpdateCompanionBuilder,
    (
      OfflineSyncRow,
      BaseReferences<_$AppDatabase, $OfflineSyncTable, OfflineSyncRow>
    ),
    OfflineSyncRow,
    PrefetchHooks Function()>;
typedef $$PendingOrdersTableCreateCompanionBuilder = PendingOrdersCompanion
    Function({
  required String idempotencyKey,
  required int userId,
  required String customerId,
  required String customerName,
  Value<String?> note,
  required DateTime createdAt,
  required int expectedTotalKurus,
  required String status,
  Value<String?> message,
  Value<int?> serverTotalKurus,
  required bool maybeSent,
  Value<int> rowid,
});
typedef $$PendingOrdersTableUpdateCompanionBuilder = PendingOrdersCompanion
    Function({
  Value<String> idempotencyKey,
  Value<int> userId,
  Value<String> customerId,
  Value<String> customerName,
  Value<String?> note,
  Value<DateTime> createdAt,
  Value<int> expectedTotalKurus,
  Value<String> status,
  Value<String?> message,
  Value<int?> serverTotalKurus,
  Value<bool> maybeSent,
  Value<int> rowid,
});

class $$PendingOrdersTableFilterComposer
    extends Composer<_$AppDatabase, $PendingOrdersTable> {
  $$PendingOrdersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get idempotencyKey => $composableBuilder(
      column: $table.idempotencyKey,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get customerId => $composableBuilder(
      column: $table.customerId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get customerName => $composableBuilder(
      column: $table.customerName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get expectedTotalKurus => $composableBuilder(
      column: $table.expectedTotalKurus,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get message => $composableBuilder(
      column: $table.message, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get serverTotalKurus => $composableBuilder(
      column: $table.serverTotalKurus,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get maybeSent => $composableBuilder(
      column: $table.maybeSent, builder: (column) => ColumnFilters(column));
}

class $$PendingOrdersTableOrderingComposer
    extends Composer<_$AppDatabase, $PendingOrdersTable> {
  $$PendingOrdersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get idempotencyKey => $composableBuilder(
      column: $table.idempotencyKey,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get customerId => $composableBuilder(
      column: $table.customerId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get customerName => $composableBuilder(
      column: $table.customerName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get expectedTotalKurus => $composableBuilder(
      column: $table.expectedTotalKurus,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get message => $composableBuilder(
      column: $table.message, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get serverTotalKurus => $composableBuilder(
      column: $table.serverTotalKurus,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get maybeSent => $composableBuilder(
      column: $table.maybeSent, builder: (column) => ColumnOrderings(column));
}

class $$PendingOrdersTableAnnotationComposer
    extends Composer<_$AppDatabase, $PendingOrdersTable> {
  $$PendingOrdersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get idempotencyKey => $composableBuilder(
      column: $table.idempotencyKey, builder: (column) => column);

  GeneratedColumn<int> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get customerId => $composableBuilder(
      column: $table.customerId, builder: (column) => column);

  GeneratedColumn<String> get customerName => $composableBuilder(
      column: $table.customerName, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get expectedTotalKurus => $composableBuilder(
      column: $table.expectedTotalKurus, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get message =>
      $composableBuilder(column: $table.message, builder: (column) => column);

  GeneratedColumn<int> get serverTotalKurus => $composableBuilder(
      column: $table.serverTotalKurus, builder: (column) => column);

  GeneratedColumn<bool> get maybeSent =>
      $composableBuilder(column: $table.maybeSent, builder: (column) => column);
}

class $$PendingOrdersTableTableManager extends RootTableManager<
    _$AppDatabase,
    $PendingOrdersTable,
    PendingOrderRow,
    $$PendingOrdersTableFilterComposer,
    $$PendingOrdersTableOrderingComposer,
    $$PendingOrdersTableAnnotationComposer,
    $$PendingOrdersTableCreateCompanionBuilder,
    $$PendingOrdersTableUpdateCompanionBuilder,
    (
      PendingOrderRow,
      BaseReferences<_$AppDatabase, $PendingOrdersTable, PendingOrderRow>
    ),
    PendingOrderRow,
    PrefetchHooks Function()> {
  $$PendingOrdersTableTableManager(_$AppDatabase db, $PendingOrdersTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PendingOrdersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PendingOrdersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PendingOrdersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> idempotencyKey = const Value.absent(),
            Value<int> userId = const Value.absent(),
            Value<String> customerId = const Value.absent(),
            Value<String> customerName = const Value.absent(),
            Value<String?> note = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> expectedTotalKurus = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String?> message = const Value.absent(),
            Value<int?> serverTotalKurus = const Value.absent(),
            Value<bool> maybeSent = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PendingOrdersCompanion(
            idempotencyKey: idempotencyKey,
            userId: userId,
            customerId: customerId,
            customerName: customerName,
            note: note,
            createdAt: createdAt,
            expectedTotalKurus: expectedTotalKurus,
            status: status,
            message: message,
            serverTotalKurus: serverTotalKurus,
            maybeSent: maybeSent,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String idempotencyKey,
            required int userId,
            required String customerId,
            required String customerName,
            Value<String?> note = const Value.absent(),
            required DateTime createdAt,
            required int expectedTotalKurus,
            required String status,
            Value<String?> message = const Value.absent(),
            Value<int?> serverTotalKurus = const Value.absent(),
            required bool maybeSent,
            Value<int> rowid = const Value.absent(),
          }) =>
              PendingOrdersCompanion.insert(
            idempotencyKey: idempotencyKey,
            userId: userId,
            customerId: customerId,
            customerName: customerName,
            note: note,
            createdAt: createdAt,
            expectedTotalKurus: expectedTotalKurus,
            status: status,
            message: message,
            serverTotalKurus: serverTotalKurus,
            maybeSent: maybeSent,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$PendingOrdersTable, PendingOrderRow>(table),
                    BaseReferences<_$AppDatabase, $PendingOrdersTable,
                        PendingOrderRow>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$PendingOrdersTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $PendingOrdersTable,
    PendingOrderRow,
    $$PendingOrdersTableFilterComposer,
    $$PendingOrdersTableOrderingComposer,
    $$PendingOrdersTableAnnotationComposer,
    $$PendingOrdersTableCreateCompanionBuilder,
    $$PendingOrdersTableUpdateCompanionBuilder,
    (
      PendingOrderRow,
      BaseReferences<_$AppDatabase, $PendingOrdersTable, PendingOrderRow>
    ),
    PendingOrderRow,
    PrefetchHooks Function()>;
typedef $$PendingOrderLinesTableCreateCompanionBuilder
    = PendingOrderLinesCompanion Function({
  required String idempotencyKey,
  required int position,
  required String barcode,
  required String productName,
  required int unitsPerCase,
  required int quantity,
  required int unitPriceKurus,
  required int vatRate,
  Value<int> rowid,
});
typedef $$PendingOrderLinesTableUpdateCompanionBuilder
    = PendingOrderLinesCompanion Function({
  Value<String> idempotencyKey,
  Value<int> position,
  Value<String> barcode,
  Value<String> productName,
  Value<int> unitsPerCase,
  Value<int> quantity,
  Value<int> unitPriceKurus,
  Value<int> vatRate,
  Value<int> rowid,
});

class $$PendingOrderLinesTableFilterComposer
    extends Composer<_$AppDatabase, $PendingOrderLinesTable> {
  $$PendingOrderLinesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get idempotencyKey => $composableBuilder(
      column: $table.idempotencyKey,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get position => $composableBuilder(
      column: $table.position, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get barcode => $composableBuilder(
      column: $table.barcode, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get productName => $composableBuilder(
      column: $table.productName, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get unitsPerCase => $composableBuilder(
      column: $table.unitsPerCase, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get quantity => $composableBuilder(
      column: $table.quantity, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get unitPriceKurus => $composableBuilder(
      column: $table.unitPriceKurus,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get vatRate => $composableBuilder(
      column: $table.vatRate, builder: (column) => ColumnFilters(column));
}

class $$PendingOrderLinesTableOrderingComposer
    extends Composer<_$AppDatabase, $PendingOrderLinesTable> {
  $$PendingOrderLinesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get idempotencyKey => $composableBuilder(
      column: $table.idempotencyKey,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get position => $composableBuilder(
      column: $table.position, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get barcode => $composableBuilder(
      column: $table.barcode, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get productName => $composableBuilder(
      column: $table.productName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get unitsPerCase => $composableBuilder(
      column: $table.unitsPerCase,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get quantity => $composableBuilder(
      column: $table.quantity, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get unitPriceKurus => $composableBuilder(
      column: $table.unitPriceKurus,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get vatRate => $composableBuilder(
      column: $table.vatRate, builder: (column) => ColumnOrderings(column));
}

class $$PendingOrderLinesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PendingOrderLinesTable> {
  $$PendingOrderLinesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get idempotencyKey => $composableBuilder(
      column: $table.idempotencyKey, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get barcode =>
      $composableBuilder(column: $table.barcode, builder: (column) => column);

  GeneratedColumn<String> get productName => $composableBuilder(
      column: $table.productName, builder: (column) => column);

  GeneratedColumn<int> get unitsPerCase => $composableBuilder(
      column: $table.unitsPerCase, builder: (column) => column);

  GeneratedColumn<int> get quantity =>
      $composableBuilder(column: $table.quantity, builder: (column) => column);

  GeneratedColumn<int> get unitPriceKurus => $composableBuilder(
      column: $table.unitPriceKurus, builder: (column) => column);

  GeneratedColumn<int> get vatRate =>
      $composableBuilder(column: $table.vatRate, builder: (column) => column);
}

class $$PendingOrderLinesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $PendingOrderLinesTable,
    PendingOrderLineRow,
    $$PendingOrderLinesTableFilterComposer,
    $$PendingOrderLinesTableOrderingComposer,
    $$PendingOrderLinesTableAnnotationComposer,
    $$PendingOrderLinesTableCreateCompanionBuilder,
    $$PendingOrderLinesTableUpdateCompanionBuilder,
    (
      PendingOrderLineRow,
      BaseReferences<_$AppDatabase, $PendingOrderLinesTable,
          PendingOrderLineRow>
    ),
    PendingOrderLineRow,
    PrefetchHooks Function()> {
  $$PendingOrderLinesTableTableManager(
      _$AppDatabase db, $PendingOrderLinesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PendingOrderLinesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PendingOrderLinesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PendingOrderLinesTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> idempotencyKey = const Value.absent(),
            Value<int> position = const Value.absent(),
            Value<String> barcode = const Value.absent(),
            Value<String> productName = const Value.absent(),
            Value<int> unitsPerCase = const Value.absent(),
            Value<int> quantity = const Value.absent(),
            Value<int> unitPriceKurus = const Value.absent(),
            Value<int> vatRate = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PendingOrderLinesCompanion(
            idempotencyKey: idempotencyKey,
            position: position,
            barcode: barcode,
            productName: productName,
            unitsPerCase: unitsPerCase,
            quantity: quantity,
            unitPriceKurus: unitPriceKurus,
            vatRate: vatRate,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String idempotencyKey,
            required int position,
            required String barcode,
            required String productName,
            required int unitsPerCase,
            required int quantity,
            required int unitPriceKurus,
            required int vatRate,
            Value<int> rowid = const Value.absent(),
          }) =>
              PendingOrderLinesCompanion.insert(
            idempotencyKey: idempotencyKey,
            position: position,
            barcode: barcode,
            productName: productName,
            unitsPerCase: unitsPerCase,
            quantity: quantity,
            unitPriceKurus: unitPriceKurus,
            vatRate: vatRate,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$PendingOrderLinesTable, PendingOrderLineRow>(
                        table),
                    BaseReferences<_$AppDatabase, $PendingOrderLinesTable,
                        PendingOrderLineRow>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$PendingOrderLinesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $PendingOrderLinesTable,
    PendingOrderLineRow,
    $$PendingOrderLinesTableFilterComposer,
    $$PendingOrderLinesTableOrderingComposer,
    $$PendingOrderLinesTableAnnotationComposer,
    $$PendingOrderLinesTableCreateCompanionBuilder,
    $$PendingOrderLinesTableUpdateCompanionBuilder,
    (
      PendingOrderLineRow,
      BaseReferences<_$AppDatabase, $PendingOrderLinesTable,
          PendingOrderLineRow>
    ),
    PendingOrderLineRow,
    PrefetchHooks Function()>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$OfflineProductsTableTableManager get offlineProducts =>
      $$OfflineProductsTableTableManager(_db, _db.offlineProducts);
  $$OfflineBrandsTableTableManager get offlineBrands =>
      $$OfflineBrandsTableTableManager(_db, _db.offlineBrands);
  $$OfflineCategoriesTableTableManager get offlineCategories =>
      $$OfflineCategoriesTableTableManager(_db, _db.offlineCategories);
  $$OfflineCustomersTableTableManager get offlineCustomers =>
      $$OfflineCustomersTableTableManager(_db, _db.offlineCustomers);
  $$OfflineCustomerPricesTableTableManager get offlineCustomerPrices =>
      $$OfflineCustomerPricesTableTableManager(_db, _db.offlineCustomerPrices);
  $$OfflineSyncTableTableManager get offlineSync =>
      $$OfflineSyncTableTableManager(_db, _db.offlineSync);
  $$PendingOrdersTableTableManager get pendingOrders =>
      $$PendingOrdersTableTableManager(_db, _db.pendingOrders);
  $$PendingOrderLinesTableTableManager get pendingOrderLines =>
      $$PendingOrderLinesTableTableManager(_db, _db.pendingOrderLines);
}
