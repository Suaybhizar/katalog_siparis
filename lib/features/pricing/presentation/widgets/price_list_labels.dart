import 'package:material_ui/material_ui.dart';

import '../../../../core/formatting/istanbul_time.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/price_list.dart';

/// Gecerlilik araligi, gun bazinda ve iki uc dahil (Istanbul).
String describeValidity(PriceList list) {
  final first = ValidityRange.firstDay(list.validFrom);
  final last = ValidityRange.lastDay(list.validTo);
  String day(DateTime d) => formatIstanbulDate(istanbulDayStartUtc(d));
  return switch ((first, last)) {
    (null, null) => 'Süresiz',
    (final f?, null) => '${day(f)} tarihinden itibaren',
    (null, final l?) => '${day(l)} tarihine kadar',
    (final f?, final l?) => '${day(f)} – ${day(l)}',
  };
}

/// "Varsayılan" ve "Geçerli değil" etiketleri.
class PriceListBadges extends StatelessWidget {
  const PriceListBadges({super.key, required this.list});

  final PriceList list;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        if (list.isDefault)
          const Chip(
            label: Text('Varsayılan'),
            visualDensity: VisualDensity.compact,
            backgroundColor: AppColors.plumSoft,
          ),
        if (!list.isCurrentlyValid)
          const Chip(
            label: Text('Geçerli değil'),
            visualDensity: VisualDensity.compact,
            backgroundColor: AppColors.sunken,
          ),
      ],
    );
  }
}
