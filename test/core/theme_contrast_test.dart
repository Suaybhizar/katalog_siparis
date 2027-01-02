import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// WCAG 2.2 AA: normal boydaki yazi ile zemin arasinda en az 4,5:1.
double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

void main() {
  const texts = {
    'ink': AppColors.ink,
    'inkMuted': AppColors.inkMuted,
    'inkFaint': AppColors.inkFaint,
    'plum': AppColors.plum,
    'clay': AppColors.clay,
    'champagne': AppColors.champagne,
    'error': AppColors.error,
  };
  const grounds = {
    'porcelain': AppColors.porcelain,
    'surface': AppColors.surface,
  };
  for (final text in texts.entries) {
    for (final ground in grounds.entries) {
      test('${text.key} yazisi ${ground.key} zemininde okunur', () {
        expect(_contrast(text.value, ground.value), greaterThanOrEqualTo(4.5));
      });
    }
  }

  test('Rozet ve cip yazilari kendi zemininde okunur', () {
    expect(_contrast(AppColors.champagne, AppColors.champagneSoft),
        greaterThanOrEqualTo(4.5));
    expect(_contrast(AppColors.plum, AppColors.plumSoft),
        greaterThanOrEqualTo(4.5));
    expect(_contrast(AppColors.inkMuted, AppColors.sunken),
        greaterThanOrEqualTo(4.5));
  });
}
