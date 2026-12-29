import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../domain/sales_reports.dart';
import 'report_card.dart';

/// Sıralamadaki tek kayıt. [measure] yalnızca çubuk boyu içindir.
class RankedBar {
  const RankedBar({
    required this.title,
    required this.subtitle,
    required this.valueText,
    required this.measure,
  });

  final String title;
  final String subtitle;
  final String valueText;
  final int measure;
}

/// Büyükten küçüğe yatay çubuklu liste. Çubuklar ilk kayda oranlıdır.
/// Listeye sığmayanlar [other] satırında, çubuksuz toplanır.
class RankedBarList extends StatelessWidget {
  const RankedBarList({super.key, required this.bars, this.other});

  final List<RankedBar> bars;
  final RankedBar? other;

  @override
  Widget build(BuildContext context) {
    final max = bars.fold(0, (m, b) => b.measure > m ? b.measure : m);
    return ReportCard(
      children: [
        for (final (i, bar) in bars.indexed) ...[
          if (i > 0) const Divider(height: 1, color: AppColors.line),
          _Row(
            key: Key('ranked-bar-$i'),
            title: '${i + 1}. ${bar.title}',
            bar: bar,
            fraction: max <= 0 ? 0 : (bar.measure / max).clamp(0.0, 1.0),
          ),
        ],
        if (other case final other?) ...[
          const Divider(height: 1, color: AppColors.line),
          _Row(
            key: const Key('ranked-bar-other'),
            title: other.title,
            bar: other,
          ),
        ],
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.title,
    required this.bar,
    this.fraction,
  });

  final String title;
  final RankedBar bar;

  /// null: çubuk çizilmez.
  final double? fraction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.lg, vertical: AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Sığmazsa (büyük yazı, uzun ad) tutar bölünmeden alta iner.
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: AppSpace.md,
              children: [
                Text(title, style: textTheme.titleSmall),
                Text(
                  bar.valueText,
                  style: textTheme.titleSmall
                      ?.copyWith(fontFeatures: AppTheme.tabularFigures),
                ),
              ],
            ),
            if (fraction case final fraction?) ...[
              const SizedBox(height: AppSpace.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: fraction,
                  child: Container(
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.plum,
                      borderRadius:
                          BorderRadius.horizontal(right: Radius.circular(4)),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpace.xs),
            Text(
              bar.subtitle,
              style: textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Listenin üstündeki toplam: etiket, büyük tutar ve açıklama.
class ReportTotal extends StatelessWidget {
  const ReportTotal({
    super.key,
    required this.label,
    required this.value,
    required this.caption,
  });

  final String label;
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: textTheme.labelLarge?.copyWith(color: AppColors.inkMuted)),
          Text(value,
              key: const Key('report-total'),
              style: textTheme.titleLarge?.copyWith(color: AppColors.ink)),
          Text(caption,
              style: textTheme.bodySmall?.copyWith(color: AppColors.inkMuted)),
        ],
      ),
    );
  }
}

/// Listeyi üst sınıra ([SalesReportLimit.max]) kadar uzatır.
class ShowMoreButton extends StatelessWidget {
  const ShowMoreButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.md),
        child: Center(
          child: OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
            child: const Text("İlk ${SalesReportLimit.max}'ü göster"),
          ),
        ),
      );
}
