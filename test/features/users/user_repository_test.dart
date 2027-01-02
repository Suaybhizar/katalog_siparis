import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/text/password_rules.dart';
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
        'canChangeOrderStatus': false,
      });
      expect(user.customer?.id, '5');
      expect(user.customer?.name, 'Firma');
      expect(user.isLockedOut, isTrue);
    });

    test('ekleme: personel izni govdede true gider', () async {
      await repo.createUser(
          const UserDraft(
              fullName: 'P', role: UserRole.staff, canChangeOrderStatus: true),
          email: 'p@b.c',
          password: 'gizli-sifre1');
      expect(server.request.data, containsPair('role', 'Staff'));
      expect(server.request.data, containsPair('canChangeOrderStatus', true));
    });

    test('guncellemede e-posta ve sifre gitmez, surum gider', () async {
      await repo.updateUser(
          9, const UserDraft(fullName: 'X', role: UserRole.staff),
          rowVersion: 'AAAA');
      expect(server.request.data, {
        'fullName': 'X',
        'role': 'Staff',
        'customerId': null,
        'canChangeOrderStatus': false,
        'isActive': true,
        'rowVersion': 'AAAA',
      });
    });

    test('guncelleme: salesRep izni acikca true gider', () async {
      await repo.updateUser(
          9,
          const UserDraft(
              fullName: 'T',
              role: UserRole.salesRep,
              canChangeOrderStatus: true),
          rowVersion: 'AAAA');
      expect(server.request.data, containsPair('role', 'SalesRep'));
      expect(server.request.data, containsPair('canChangeOrderStatus', true));
    });

    test('okuma: izin veren ve tarih JSON\'dan gelir; yoksa izin yok', () {
      final granted = managedUserFromJson({
        ..._json,
        'role': 'Staff',
        'customerId': null,
        'customerTitle': null,
        'orderStatusGrantedByName': 'Sistem Yöneticisi',
        'orderStatusGrantedAt': '2026-12-24T09:00:00Z',
      });
      expect(granted.canChangeOrderStatus, isTrue);
      expect(granted.orderPermission!.grantedByName, 'Sistem Yöneticisi');
      expect(granted.orderPermission!.grantedAt.toUtc(),
          DateTime.utc(2026, 12, 24, 9));

      final none = managedUserFromJson({
        ..._json,
        'role': 'Staff',
        'customerId': null,
        'customerTitle': null,
      });
      expect(none.canChangeOrderStatus, isFalse);
      expect(none.orderPermission, isNull);
    });

    test('sifre sifirlama yolu', () async {
      await repo.resetPassword(9, 'yeni-sifre-1');
      expect(server.request.path, '/users/9/password');
      expect(server.request.data, {'newPassword': 'yeni-sifre-1'});
    });
  });

  test('kurallar: sifre, e-posta', () {
    expect(PasswordRules.validate('kisa1'), contains('en az 10'));
    expect(PasswordRules.validate('a' * 201), contains('en fazla 200'));
    // Harf-rakam zorunlulugu yok (D-061); yaygin sifreyi sunucu reddeder.
    expect(PasswordRules.validate('uzun bir cümle'), isNull);
    expect(PasswordRules.validate('şifreçok1ğ'), isNull);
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

  group('sahte depo: siparis durumu izni', () {
    late int currentId;
    late FakeUserRepository repo;

    setUp(() {
      currentId = 1;
      repo = FakeUserRepository(currentUserId: () => currentId);
      // Ikinci yonetici: ilk verenin korunup korunmadigini gosterir.
      repo.users.add(const ManagedUser(
        id: 5,
        email: 'ikinci@katalog.local',
        fullName: 'Yönetici İkinci',
        role: UserRole.admin,
        isActive: true,
        rowVersion: '1',
      ));
    });

    test('ekleme: izin acik verilirse veren yonetici yazilir', () async {
      final user = await repo.createUser(
          const UserDraft(
              fullName: 'Yeni',
              role: UserRole.staff,
              canChangeOrderStatus: true),
          email: 'yeni@katalog.local',
          password: 'gizli-sifre1');
      expect(user.canChangeOrderStatus, isTrue);
      expect(user.orderPermission!.grantedByName, 'Sistem Yöneticisi');
    });

    test('ekleme: izin kapaliysa izin yok', () async {
      final user = await repo.createUser(
          const UserDraft(fullName: 'Yeni', role: UserRole.salesRep),
          email: 'yeni@katalog.local',
          password: 'gizli-sifre1');
      expect(user.canChangeOrderStatus, isFalse);
      expect(user.orderPermission, isNull);
    });

    test('ilk veren korunur; ayni rolde guncelleme veren degistirmez',
        () async {
      await repo.updateUser(
          2,
          const UserDraft(
              fullName: 'Örnek Personel',
              role: UserRole.staff,
              canChangeOrderStatus: true),
          rowVersion: '1');
      currentId = 5;
      final kept = await repo.updateUser(
          2,
          const UserDraft(
              fullName: 'Örnek Personel',
              role: UserRole.staff,
              canChangeOrderStatus: true),
          rowVersion: '2');
      expect(kept.orderPermission!.grantedByName, 'Sistem Yöneticisi');
    });

    test('rol degisince izin yenilenir: yeni rolde veren yeniden yazilir',
        () async {
      await repo.updateUser(
          2,
          const UserDraft(
              fullName: 'Örnek Personel',
              role: UserRole.staff,
              canChangeOrderStatus: true),
          rowVersion: '1');
      currentId = 5;
      final changed = await repo.updateUser(
          2,
          const UserDraft(
              fullName: 'Örnek Personel',
              role: UserRole.salesRep,
              canChangeOrderStatus: true),
          rowVersion: '2');
      expect(changed.orderPermission!.grantedByName, 'Yönetici İkinci');
    });

    test('rol degisip izin kapaliysa izin kalkar', () async {
      await repo.updateUser(
          2,
          const UserDraft(
              fullName: 'Örnek Personel',
              role: UserRole.salesRep,
              canChangeOrderStatus: false),
          rowVersion: '1');
      expect(repo.users.firstWhere((u) => u.id == 2).orderPermission, isNull);
    });

    test('izin kapatilinca kayit temizlenir', () async {
      await repo.updateUser(
          2,
          const UserDraft(
              fullName: 'Örnek Personel',
              role: UserRole.staff,
              canChangeOrderStatus: true),
          rowVersion: '1');
      await repo.updateUser(
          2, const UserDraft(fullName: 'Örnek Personel', role: UserRole.staff),
          rowVersion: '2');
      expect(repo.users.firstWhere((u) => u.id == 2).orderPermission, isNull);
    });

    test('Admin ve Bayi icin izin 400 doner', () async {
      final cases = [
        const UserDraft(
            fullName: 'X', role: UserRole.admin, canChangeOrderStatus: true),
        const UserDraft(
            fullName: 'X',
            role: UserRole.dealer,
            customer: UserCustomer(id: 'C001', name: 'Firma'),
            canChangeOrderStatus: true),
      ];
      for (final draft in cases) {
        try {
          await repo.updateUser(4, draft, rowVersion: '1');
          fail('400 beklenirdi: ${draft.role.name}');
        } catch (e) {
          expect(apiFieldErrors(e).keys, contains('canChangeOrderStatus'),
              reason: draft.role.name);
        }
      }
    });
  });
}
