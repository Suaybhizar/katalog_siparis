import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/router/auth_redirect.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';

import '../../helpers/auth_overrides.dart';

String? redirect(String location, {bool loading = false, UserRole? role}) =>
    authRedirect(
      loading: loading,
      user: role == null ? null : demoUser(role),
      uri: Uri.parse(location),
    );

void main() {
  group('oturum yuklenirken', () {
    test('acilis ekranina gider, hedef adresi saklar', () {
      expect(
          redirect('/orders/5', loading: true), '/splash?from=%2Forders%2F5');
      expect(redirect('/', loading: true), '/splash');
      expect(redirect('/splash', loading: true), isNull);
    });
  });

  group('giris yokken', () {
    test('her adres giris ekranina gider', () {
      expect(redirect('/'), '/login');
      expect(redirect('/cart'), '/login?from=%2Fcart');
      expect(redirect('/login'), isNull);
      // Eski surum giris yapamiyorsa da guncellenebilsin.
      expect(redirect('/update'), isNull);
      expect(redirect('/password'), '/login?from=%2Fpassword');
    });

    test('acilis ekranindaki hedef giris ekranina tasinir', () {
      expect(redirect('/splash?from=%2Forders'), '/login?from=%2Forders');
    });
  });

  group('giris yapilmis', () {
    test('giris ekranindan hedefe veya kataloga doner', () {
      expect(redirect('/login', role: UserRole.salesRep), '/');
      expect(redirect('/login?from=%2Forders%2F3', role: UserRole.salesRep),
          '/orders/3');
      expect(redirect('/splash?from=%2Fcart', role: UserRole.admin), '/cart');
    });

    test('dis adrese yonlendirilmez', () {
      expect(
          redirect('/login?from=%2F%2Fkotu.site', role: UserRole.admin), '/');
      expect(
          redirect('/login?from=https%3A%2F%2Fkotu.site', role: UserRole.admin),
          '/');
    });

    test('siparis veren roller her ekrani acar', () {
      for (final role in [UserRole.admin, UserRole.staff, UserRole.salesRep]) {
        expect(redirect('/cart', role: role), isNull);
        expect(redirect('/customers', role: role), isNull);
      }
    });

    test('bayi sepete girer, musteri secimine giremez (D-044)', () {
      expect(redirect('/cart', role: UserRole.dealer), isNull);
      expect(redirect('/customers', role: UserRole.dealer), '/');
      expect(redirect('/login?from=%2Fcart', role: UserRole.dealer), '/cart');
      expect(redirect('/orders', role: UserRole.dealer), isNull);
      expect(redirect('/product/8690000000011', role: UserRole.dealer), isNull);
    });

    test('yonetim ekranlarini admin acar; Personel yalnizca raporlari', () {
      expect(redirect('/admin', role: UserRole.admin), isNull);
      expect(redirect('/admin/customers/5', role: UserRole.admin), isNull);
      expect(
          redirect('/admin/customers/5/prices', role: UserRole.admin), isNull);
      expect(redirect('/admin/reports/order-summary', role: UserRole.admin),
          isNull);
      for (final role in [UserRole.staff, UserRole.salesRep, UserRole.dealer]) {
        expect(redirect('/admin/price-lists', role: role), '/');
        expect(redirect('/admin/price-lists/1/edit', role: role), '/');
        expect(redirect('/admin/customers/5/prices', role: role), '/');
        // "/admin/reportsx" rapor sayilmaz.
        expect(redirect('/admin/reportsx', role: role), '/');
      }
      for (final role in [UserRole.salesRep, UserRole.dealer]) {
        expect(redirect('/admin', role: role), '/');
        expect(redirect('/admin/reports/order-summary', role: role), '/');
        expect(redirect('/login?from=%2Fadmin', role: role), '/');
      }
      expect(redirect('/admin', role: UserRole.staff), isNull);
      expect(redirect('/admin/reports/order-summary', role: UserRole.staff),
          isNull);
      expect(redirect('/login?from=%2Fadmin', role: UserRole.staff), '/admin');
      expect(redirect('/login?from=%2Fadmin', role: UserRole.admin), '/admin');
      // "/administration" gibi benzer adresler yonetim sayilmaz.
      expect(redirect('/adminx', role: UserRole.staff), isNull);
    });
  });
}
