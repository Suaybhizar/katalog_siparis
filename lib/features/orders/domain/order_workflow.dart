import '../../auth/domain/user_role.dart';
import 'order_status.dart';

/// Sunucudaki durum makinesinin (OrderWorkflow.cs, D-039, D-044, D-057)
/// istemci kopyasi.
/// Yalnizca sahte veriyle calisirken kullanilir; gercek API izin verilen
/// gecisleri kendisi dondurur ve asil kontrolu yapar.
abstract final class OrderWorkflow {
  static const _next = {
    OrderStatus.draft: [OrderStatus.submitted, OrderStatus.cancelled],
    OrderStatus.submitted: [OrderStatus.approved, OrderStatus.cancelled],
    OrderStatus.approved: [OrderStatus.preparing, OrderStatus.cancelled],
    OrderStatus.preparing: [OrderStatus.shipped, OrderStatus.cancelled],
    OrderStatus.shipped: [OrderStatus.delivered, OrderStatus.cancelled],
    OrderStatus.delivered: <OrderStatus>[],
    OrderStatus.cancelled: <OrderStatus>[],
  };

  static List<OrderStatus> nextStatuses(OrderStatus from) => _next[from]!;

  static bool canTransition(OrderStatus from, OrderStatus to) =>
      nextStatuses(from).contains(to);

  /// Yonetici izni olmadan: Admin gecerli her gecisi yapar; Personel ve Satis
  /// Temsilcisi yalnizca kendi siparisini onaydan once gonderir veya iptal
  /// eder; Bayi yalnizca Gonderildi durumundaki siparisi iptal eder (kimin
  /// girdigine bakilmaz).
  static bool isAllowedByRole(UserRole role,
      {required bool createdByUser,
      required OrderStatus from,
      required OrderStatus to}) {
    if (!canTransition(from, to)) return false;
    return switch (role) {
      UserRole.admin => true,
      UserRole.staff || UserRole.salesRep => createdByUser &&
          (from == OrderStatus.draft ||
              (from == OrderStatus.submitted && to == OrderStatus.cancelled)),
      UserRole.dealer =>
        from == OrderStatus.submitted && to == OrderStatus.cancelled,
    };
  }

  static bool isAllowed(UserRole role,
          {required bool createdByUser,
          required bool hasPermission,
          required OrderStatus from,
          required OrderStatus to}) =>
      isAllowedByRole(role, createdByUser: createdByUser, from: from, to: to) ||
      (hasPermission && role.canHoldOrderPermission && canTransition(from, to));

  static List<OrderStatus> allowedFor(UserRole? role,
          {required bool createdByUser,
          required bool hasPermission,
          required OrderStatus from}) =>
      role == null
          ? const []
          : [
              for (final to in nextStatuses(from))
                if (isAllowed(role,
                    createdByUser: createdByUser,
                    hasPermission: hasPermission,
                    from: from,
                    to: to))
                  to,
            ];
}
