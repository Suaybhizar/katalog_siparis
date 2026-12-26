import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';

/// Kameranin calismama nedeni; okuma paketinin hatalarindan bagimsiz.
enum CameraProblem {
  permission(
    Icons.no_photography_outlined,
    'Kamera izni kapalı',
    'Barkod okutmak için kamera izni verin. Ayarlarda İzinler > Kamera '
        'bölümünden açabilirsiniz.',
  ),
  inUse(
    Icons.videocam_off_outlined,
    'Kamera kullanımda',
    'Kamerayı kullanan diğer uygulamayı kapatıp tekrar deneyin.',
  ),
  missing(
    Icons.no_photography_outlined,
    'Kamera bulunamadı',
    'Bu cihazda kullanılabilecek bir kamera yok.',
  ),
  failed(
    Icons.error_outline_rounded,
    'Kamera açılamadı',
    'Tekrar deneyin.',
  );

  const CameraProblem(this.icon, this.title, this.message);

  final IconData icon;
  final String title;
  final String message;
}

/// Kamera alaninda, goruntunun yerine. Elle giris bundan etkilenmez.
class CameraProblemView extends StatelessWidget {
  const CameraProblemView({
    super.key,
    required this.problem,
    required this.onRetry,
    required this.onOpenSettings,
  });

  final CameraProblem problem;
  final VoidCallback onRetry;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ColoredBox(
      color: AppColors.sunken,
      // Alan kucuk, yazi buyuk olabilir: tasmak yerine kayar.
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Column(
            children: [
              Icon(problem.icon, size: 32, color: AppColors.plum),
              const SizedBox(height: AppSpace.sm),
              Text(
                problem.title,
                textAlign: TextAlign.center,
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpace.xs),
              Text(
                '${problem.message}\nBarkodu elle de yazabilirsiniz.',
                textAlign: TextAlign.center,
                style:
                    textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted),
              ),
              if (problem != CameraProblem.missing) ...[
                const SizedBox(height: AppSpace.md),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: AppSpace.sm,
                  children: [
                    if (problem == CameraProblem.permission)
                      FilledButton(
                        onPressed: onOpenSettings,
                        child: const Text('Ayarları aç'),
                      ),
                    OutlinedButton(
                      onPressed: onRetry,
                      child: const Text('Tekrar dene'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
