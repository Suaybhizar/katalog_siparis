import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../auth/application/auth_controller.dart';
import '../../../core/router/account_menu.dart';

/// Yonetim bolumu. Admin hepsini, Personel yalnizca [adminOnly] olmayanlari
/// gorur (sekme ve /admin korumasi); bu yalnizca gorunum icindir, asil yetki
/// sunucudadir (403).
class AdminSection {
  const AdminSection({
    required this.title,
    required this.description,
    required this.icon,
    this.path,
    this.adminOnly = true,
  });

  final String title;
  final String description;
  final IconData icon;

  /// Ekran henuz yoksa null: kart "Yakında" olarak pasif gorunur.
  final String? path;

  /// false ise Personel de gorur (raporlar).
  final bool adminOnly;
}

const adminSections = [
  AdminSection(
    title: 'Sipariş özeti',
    description: 'Seçtiğin tarih aralığında günlük ve aylık sipariş sayısı '
        've KDV dahil toplam.',
    icon: Icons.insights_outlined,
    path: '/admin/reports/order-summary',
    adminOnly: false,
  ),
  AdminSection(
    title: 'Müşteri satışları',
    description: 'Hangi müşteri ne kadar aldı: sipariş sayısı ve toplam '
        'tutar, büyükten küçüğe.',
    icon: Icons.leaderboard_outlined,
    path: '/admin/reports/customer-sales',
    adminOnly: false,
  ),
  AdminSection(
    title: 'En çok satanlar',
    description: 'En çok satan ürünler; tutara veya adete göre sırala.',
    icon: Icons.trending_up_rounded,
    path: '/admin/reports/top-products',
    adminOnly: false,
  ),
  AdminSection(
    title: 'Ürünler',
    description: 'Ürün ekle, düzenle, pasife al veya sil; genel fiyatı ve '
        'görseli belirle.',
    icon: Icons.inventory_2_outlined,
    path: '/admin/products',
  ),
  AdminSection(
    title: 'Marka ve kategoriler',
    description: 'Marka ve kategori ekle, adını değiştir, alt kategori '
        'oluştur veya sil.',
    icon: Icons.category_outlined,
    path: '/admin/catalog',
  ),
  AdminSection(
    title: 'Excel aktarımı',
    description: 'Ürünleri ve liste fiyatlarını Excel ile toplu aktar; hatalı '
        'satırların raporunu indir.',
    icon: Icons.upload_file_outlined,
    path: '/admin/imports',
  ),
  AdminSection(
    title: 'Müşteriler',
    description: 'Müşteri ekle, düzenle; fiyat listesi, temsilci ve '
        'müşteriye özel fiyatlar.',
    icon: Icons.storefront_outlined,
    path: '/admin/customers',
  ),
  AdminSection(
    title: 'Fiyat listeleri',
    description: 'Liste ekle, varsayılan listeyi ve geçerlilik tarihlerini '
        'belirle, ürün fiyatlarını gir.',
    icon: Icons.sell_outlined,
    path: '/admin/price-lists',
  ),
  AdminSection(
    title: 'Kullanıcılar',
    description: 'Kullanıcı ekle, rolünü ve durumunu değiştir, şifresini '
        'sıfırla.',
    icon: Icons.people_outline,
    path: '/admin/users',
  ),
];

class AdminHomeScreen extends ConsumerWidget {
  const AdminHomeScreen({super.key, this.sections = adminSections});

  final List<AdminSection> sections;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(currentUserProvider)?.role.isAdmin ?? false;
    final visible = [
      for (final s in sections)
        if (isAdmin || !s.adminOnly) s,
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Yönetim'),
        actions: const [AccountMenuButton()],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          // Telefon tek, tablet ve genis ekran iki sutun. Kart yuksekligi
          // icerige gore uzar (buyuk yazi tipinde tasma olmaz).
          const maxWidth = 960.0;
          const padding = AppSpace.lg;
          const gap = AppSpace.md;
          final columns = constraints.maxWidth >= Breakpoints.medium ? 2 : 1;
          final inner = (constraints.maxWidth < maxWidth
                  ? constraints.maxWidth
                  : maxWidth) -
              2 * padding;
          final cardWidth = (inner - gap * (columns - 1)) / columns;
          return SingleChildScrollView(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: maxWidth),
                child: Padding(
                  padding: const EdgeInsets.all(padding),
                  child: Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final s in visible)
                        SizedBox(
                          width: cardWidth,
                          child: _SectionCard(section: s),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.section});

  final AdminSection section;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final path = section.path;
    final enabled = path != null;
    return Card(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? () => context.go(path) : null,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor:
                    enabled ? AppColors.plumSoft : AppColors.sunken,
                foregroundColor: enabled ? AppColors.plum : AppColors.inkFaint,
                child: Icon(section.icon),
              ),
              const SizedBox(width: AppSpace.lg),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      enabled ? section.title : '${section.title} · Yakında',
                      style: textTheme.titleMedium?.copyWith(
                        color: enabled ? AppColors.ink : AppColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Text(
                      section.description,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium
                          ?.copyWith(color: AppColors.inkMuted),
                    ),
                  ],
                ),
              ),
              if (enabled)
                const Icon(Icons.chevron_right, color: AppColors.inkMuted),
            ],
          ),
        ),
      ),
    );
  }
}
