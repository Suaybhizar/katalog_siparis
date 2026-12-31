import 'package:dio/dio.dart';

import '../../../core/paging/paged_result.dart';
import '../../../core/paging/paged_result_dto.dart';
import '../../auth/domain/user_role.dart';
import '../domain/managed_user.dart';
import '../domain/user_repository.dart';

///   GET  /users?page&pageSize&role&isActive
///   POST /users, GET ve PUT /users/{id}
///   POST /users/{id}/password
class ApiUserRepository implements UserRepository {
  ApiUserRepository(this._dio);

  final Dio _dio;

  @override
  Future<PagedResult<ManagedUser>> getUsers(UserQuery query) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/users',
      queryParameters: {
        'page': query.page,
        'pageSize': query.pageSize,
        if (query.role != null) 'role': query.role!.apiName,
        if (query.isActive != null) 'isActive': query.isActive,
      },
    );
    return pagedResultFromJson(
      response.data ?? const {},
      managedUserFromJson,
      pageSize: query.pageSize,
    );
  }

  @override
  Future<ManagedUser> getUser(int id) async {
    final response = await _dio.get<Map<String, dynamic>>('/users/$id');
    return managedUserFromJson(response.data!);
  }

  @override
  Future<ManagedUser> createUser(
    UserDraft draft, {
    required String email,
    required String password,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/users',
      data: {
        'email': email.trim(),
        'password': password,
        ..._profile(draft),
      },
    );
    return managedUserFromJson(response.data!);
  }

  @override
  Future<ManagedUser> updateUser(
    int id,
    UserDraft draft, {
    required String rowVersion,
  }) async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/users/$id',
      data: {
        ..._profile(draft),
        'isActive': draft.isActive,
        'rowVersion': rowVersion,
      },
    );
    return managedUserFromJson(response.data!);
  }

  @override
  Future<void> resetPassword(int id, String newPassword) => _dio.post<void>(
        '/users/$id/password',
        data: {'newPassword': newPassword},
      );

  static Map<String, dynamic> _profile(UserDraft d) => {
        'fullName': d.fullName.trim(),
        'role': d.role.apiName,
        // Sunucudaki kimlik sayidir.
        'customerId': d.customer == null ? null : int.parse(d.customer!.id),
        'canChangeOrderStatus': d.canChangeOrderStatus,
      };
}

ManagedUser managedUserFromJson(Map<String, dynamic> json) {
  final customerId = json['customerId'];
  final grantedAt = json['orderStatusGrantedAt'] as String?;
  return ManagedUser(
    id: (json['id'] as num).toInt(),
    email: json['email'] as String,
    fullName: json['fullName'] as String,
    role: UserRole.fromApi(json['role'] as String),
    customer: customerId == null
        ? null
        : UserCustomer(
            id: '$customerId',
            name: json['customerTitle'] as String? ?? '#$customerId',
          ),
    isActive: json['isActive'] as bool,
    isLockedOut: json['isLockedOut'] as bool? ?? false,
    orderPermission: grantedAt == null
        ? null
        : OrderPermission(
            grantedByName: json['orderStatusGrantedByName'] as String? ?? '',
            grantedAt: DateTime.parse(grantedAt),
          ),
    rowVersion: json['rowVersion'] as String,
  );
}
