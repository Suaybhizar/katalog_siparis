import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../application/catalog_providers.dart';
import '../../application/catalog_view_providers.dart';
import 'category_style.dart';

/// Telefon ve dikey tablet: yatay kaydirilan kategori cipleri.
class CategoryPills extends ConsumerWidget {
  const CategoryPills({super.key, this.padding = EdgeInsets.zero});

  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    final counts = ref.watch(categoryCountsProvider);
    final selected = ref.watch(selectedCategoryProvider);
    final total = counts.values.fold<int>(0, (a, b) => a + b);

    void select(String? value) =>
        ref.read(selectedCategoryProvider.notifier).state = value;

    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: categories.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpace.sm),
        itemBuilder: (context, index) {
          if (index == 0) {
            return _Pill(
              label: 'Tümü',
              count: total,
              selected: selected == null,
              onTap: () => select(null),
            );
          }
          final category = categories[index - 1];
          return _Pill(
            label: category,
            count: counts[category] ?? 0,
            dotColor: CategoryStyle.of(category).foreground,
            selected: selected == category,
            onTap: () => select(category),
          );
        },
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.dotColor,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final foreground = selected ? Colors.white : AppColors.ink;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.plum : AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(
                color: selected ? AppColors.plum : AppColors.line,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (dotColor != null) ...[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: selected ? Colors.white : dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                ],
                Text(
                  label,
                  style: textTheme.labelLarge?.copyWith(color: foreground),
                ),
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: textTheme.labelMedium?.copyWith(
                    color: selected
                        ? Colors.white.withValues(alpha: 0.7)
                        : AppColors.inkFaint,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Yatay tablet ve web: solda sabit kategori kenar cubugu.
///
/// Genis ekranda yatay cipler yer israf eder ve kategoriler arttikca
/// gizlenir; dikey liste hepsini sayilariyla birlikte bir bakista gosterir.
class CategorySidebar extends ConsumerWidget {
  const CategorySidebar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final categories = ref.watch(categoriesProvider);
    final counts = ref.watch(categoryCountsProvider);
    final selected = ref.watch(selectedCategoryProvider);
    final total = counts.values.fold<int>(0, (a, b) => a + b);

    void select(String? value) =>
        ref.read(selectedCategoryProvider.notifier).state = value;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.xl,
        AppSpace.xxl,
        AppSpace.lg,
        AppSpace.xl,
      ),
      children: [
        Text('KATEGORİLER', style: textTheme.labelSmall),
        const SizedBox(height: AppSpace.md),
        _SidebarItem(
          label: 'Tüm ürünler',
          count: total,
          icon: Icons.grid_view_rounded,
          iconColor: AppColors.plum,
          selected: selected == null,
          onTap: () => select(null),
        ),
        for (final category in categories)
          _SidebarItem(
            label: category,
            count: counts[category] ?? 0,
            icon: CategoryStyle.of(category).icon,
            iconColor: CategoryStyle.of(category).foreground,
            selected: selected == category,
            onTap: () => select(category),
          ),
        const SizedBox(height: AppSpace.xl),
        Container(
          padding: const EdgeInsets.all(AppSpace.lg),
          decoration: BoxDecoration(
            color: AppColors.champagneSoft,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: AppColors.champagne,
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(
                  'Fiyatlar KDV hariçtir. KDV dahil tutar ve koli fiyatı '
                  'ürün detayında yer alır.',
                  style: textTheme.bodySmall?.copyWith(color: AppColors.ink),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.label,
    required this.count,
    required this.icon,
    required this.iconColor,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final IconData icon;
  final Color iconColor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? AppColors.plumSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.md,
              vertical: 10,
            ),
            child: Row(
              children: [
                Icon(icon, size: 18, color: iconColor),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Text(
                    label,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: selected ? AppColors.plum : AppColors.ink,
                    ),
                  ),
                ),
                Text(
                  '$count',
                  style: textTheme.labelMedium?.copyWith(
                    color: selected ? AppColors.plum : AppColors.inkFaint,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
