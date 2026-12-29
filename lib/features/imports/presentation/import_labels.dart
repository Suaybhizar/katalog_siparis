import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/import_job.dart';

extension ImportStatusLabel on ImportStatus {
  String get label => switch (this) {
        ImportStatus.pending => 'Bekliyor',
        ImportStatus.processing => 'Sürüyor',
        ImportStatus.completed => 'Tamamlandı',
        ImportStatus.completedWithErrors => 'Hatalı satırlar var',
        ImportStatus.failed => 'Yarıda kesildi',
      };

  IconData get icon => switch (this) {
        ImportStatus.pending => Icons.schedule,
        ImportStatus.processing => Icons.sync,
        ImportStatus.completed => Icons.check_circle_outline,
        ImportStatus.completedWithErrors => Icons.warning_amber_rounded,
        ImportStatus.failed => Icons.error_outline,
      };

  Color get color => switch (this) {
        ImportStatus.pending || ImportStatus.processing => AppColors.inkMuted,
        ImportStatus.completed => AppColors.sage,
        ImportStatus.completedWithErrors => AppColors.champagne,
        ImportStatus.failed => AppColors.error,
      };
}
