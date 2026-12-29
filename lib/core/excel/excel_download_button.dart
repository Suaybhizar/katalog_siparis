import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../network/api_error.dart';
import 'excel_transfer.dart';

/// Excel indirme düğmesi; indirme sürerken kilitli.
class ExcelDownloadButton extends ConsumerStatefulWidget {
  const ExcelDownloadButton({
    super.key,
    required this.label,
    required this.fileName,
    required this.download,
  }) : iconOnly = false;

  /// Başlık çubuğu için yalnızca simge; [label] ipucu metnidir.
  const ExcelDownloadButton.icon({
    super.key,
    this.label = 'Excel indir',
    required this.fileName,
    required this.download,
  }) : iconOnly = true;

  final String label;
  final String fileName;

  /// null: kullanıcı vazgeçti (ör. tarih seçmedi).
  final Future<Uint8List?> Function() download;
  final bool iconOnly;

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
        if (bytes != null && await save(fileName, bytes)) {
          message = '$fileName kaydedildi.';
        }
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
  Widget build(BuildContext context) {
    final icon = _busy
        ? const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.download_rounded);
    final onPressed = _busy ? null : _run;
    if (widget.iconOnly) {
      return IconButton(
        tooltip: widget.label,
        icon: icon,
        onPressed: onPressed,
      );
    }
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
      onPressed: onPressed,
      icon: icon,
      label: Text(widget.label),
    );
  }
}
