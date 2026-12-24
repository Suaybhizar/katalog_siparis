import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_colors.dart';
import '../application/excel_files.dart';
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

/// Excel indirme dugmesi; indirme surerken kilitli.
class ExcelDownloadButton extends ConsumerStatefulWidget {
  const ExcelDownloadButton({
    super.key,
    required this.label,
    required this.fileName,
    required this.download,
  });

  final String label;
  final String fileName;
  final Future<Uint8List> Function() download;

  @override
  ConsumerState<ExcelDownloadButton> createState() =>
      _ExcelDownloadButtonState();
}

class _ExcelDownloadButtonState extends ConsumerState<ExcelDownloadButton> {
  bool _busy = false;

  Future<void> _run() async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final save = ref.read(excelSaverProvider);
    final fileName = widget.fileName;
    String? message;
    try {
      final bytes = await widget.download();
      try {
        if (await save(fileName, bytes)) message = '$fileName kaydedildi.';
      } catch (_) {
        message = 'Dosya kaydedilemedi, tekrar deneyin.';
      }
    } catch (error) {
      message = apiErrorMessage(error);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (message != null) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
        onPressed: _busy ? null : _run,
        icon: _busy
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.download_rounded),
        label: Text(widget.label),
      );
}
