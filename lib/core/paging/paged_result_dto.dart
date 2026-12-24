import 'paged_result.dart';

/// Sayfali yanit; [pageSize] yanitta yoksa istenen deger kullanilir.
PagedResult<T> pagedResultFromJson<T>(
  Map<String, dynamic> json,
  T Function(Map<String, dynamic>) fromJson, {
  required int pageSize,
}) =>
    PagedResult(
      items: (json['items'] as List<dynamic>? ?? const [])
          .map((e) => fromJson(e as Map<String, dynamic>))
          .toList(),
      page: (json['page'] as num?)?.toInt() ?? 1,
      pageSize: (json['pageSize'] as num?)?.toInt() ?? pageSize,
      totalCount: (json['totalCount'] as num?)?.toInt() ?? 0,
    );
