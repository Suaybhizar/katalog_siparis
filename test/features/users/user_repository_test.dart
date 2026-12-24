import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/network/api_error.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/users/data/api_user_repository.dart';
import 'package:katalog_siparis/features/users/data/fake_user_repository.dart';
import 'package:katalog_siparis/features/users/domain/managed_user.dart';

const _json = {
  'id': 9,
  'email': 'a@b.c',
  'fullName': 'Ad',
  'role': 'Dealer',
  'customerId': 5,
  'customerTitle': 'Firma',
  'isActive': true,
  'isLockedOut': true,
  'createdAt': '2026-12-24T10:00:00Z',
  'rowVersion': 'AAAB',
};

class _Server implements HttpClientAdapter {
  late RequestOptions request;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    request = options;
    return ResponseBody.fromString(jsonEncode(_json), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType]
    });
  }

  @override
  void close({bool force = false}) {}
}

const _dealer = UserDraft(
  fullName: ' Yeni Bayi ',
  role: UserRole.dealer,
  customer: UserCustomer(id: '5', name: 'Firma'),
);

void main() {
  group('API', () {
    late _Server server;
    late ApiUserRepository repo;

    setUp(() {
      server = _Server();
      repo = ApiUserRepository(Dio(BaseOptions(baseUrl: 'https://api.test'))
        ..httpClientAdapter = server);
    });

    test('ekleme govdesi: rol adi, sayisal musteri', () async {
      final user = await repo.createUser(_dealer,
          email: ' a@b.c ', password: 'gizli-sifre1');
      expect(server.request.data, {
        'email': 'a@b.c',
        'password': 'gizli-sifre1',
        'fullName': 'Yeni Bayi',
        'role': 'Dealer',
        'customerId': 5,
      });
      expect(user.customer?.id, '5');
      expect(user.customer?.name, 'Firma');
      expect(user.isLockedOut, isTrue);
    });

    test('guncellemede e-posta ve sifre gitmez, surum gider', () async {
      await repo.updateUser(
          9, const UserDraft(fullName: 'X', role: UserRole.staff),
          rowVersion: 'AAAA');
      expect(server.request.data, {
        'fullName': 'X',
        'role': 'Staff',
        'customerId': null,
        'isActive': true,
        'rowVersion': 'AAAA',
      });
    });

    test('sifre sifirlama yolu', () async {
      await repo.resetPassword(9, 'yeni-sifre-1');
      expect(server.request.path, '/users/9/password');
      expect(server.request.data, {'newPassword': 'yeni-sifre-1'});
    });
  });

  test('kurallar: sifre, e-posta', () {
    expect(UserRules.password('kisa1'), contains('en az 10'));
    expect(UserRules.password('yalnizcaharf'), contains('rakam'));
    expect(UserRules.password('12345678901'), contains('harf'));
    expect(UserRules.password('şifreçok1ğ'), isNull);
    expect(UserRules.email('yanlis'), 'E-posta adresi geçersiz.');
    expect(UserRules.email('a@b.c'), isNull);
  });

  test('sahte depo: kayitli e-posta 409, musterisiz bayi 400', () async {
    final repo = FakeUserRepository();
    await expectLater(
        repo.createUser(_dealer,
            email: 'ADMIN@katalog.local', password: 'gizli-sifre1'),
        throwsA(predicate((e) => isConflict(e!))));
    try {
      await repo.createUser(
          const UserDraft(fullName: 'X', role: UserRole.dealer),
          email: 'x@y.z',
          password: 'gizli-sifre1');
      fail('400 beklenirdi');
    } catch (e) {
      expect(
          apiFieldErrors(e), {'customerId': UserRules.customerRequiredMessage});
    }
  });

  test('sahte depo: admin kendini pasif yapamaz; eski surum 409', () async {
    final repo = FakeUserRepository();
    try {
      await repo.updateUser(1,
          const UserDraft(fullName: 'X', role: UserRole.admin, isActive: false),
          rowVersion: '1');
      fail('400 beklenirdi');
    } catch (e) {
      expect(apiErrorMessage(e), contains('Kendi hesabınızı'));
    }
    await repo.resetPassword(2, 'yeni-sifre-1');
    await expectLater(
        repo.updateUser(2, const UserDraft(fullName: 'X', role: UserRole.staff),
            rowVersion: '1'),
        throwsA(predicate((e) => isConflict(e!))));
  });
}
