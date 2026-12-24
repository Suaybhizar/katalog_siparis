import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../application/catalog_providers.dart';
import '../../application/product_image_picker.dart';

/// Urun detayi ve urun formunda gorselin altindaki yukleme dugmesi (yalnizca
/// admin).
class ProductImageUploadButton extends ConsumerStatefulWidget {
  const ProductImageUploadButton({
    super.key,
    required this.barcode,
    this.onUploaded,
  });

  final String barcode;

  /// Basarili yuklemeden sonra (ekran hala aciksa) cagrilir.
  final VoidCallback? onUploaded;

  @override
  ConsumerState<ProductImageUploadButton> createState() =>
      _ProductImageUploadButtonState();
}

class _ProductImageUploadButtonState
    extends ConsumerState<ProductImageUploadButton> {
  /// Secici acikken ya da yuklenirken dugme kilitli.
  bool _busy = false;
  bool _uploading = false;

  Future<void> _pickAndUpload() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final Uint8List? bytes;
      try {
        bytes = await ref.read(productImagePickerProvider)();
      } catch (_) {
        if (mounted) _notify('Görsel seçilemedi, tekrar deneyin.');
        return;
      }
      if (bytes == null || !mounted) return;

      setState(() => _uploading = true);
      try {
        await ref
            .read(productImageUploaderProvider)
            .upload(widget.barcode, bytes);
        if (mounted) {
          _notify('Görsel güncellendi');
          widget.onUploaded?.call();
        }
      } catch (error) {
        if (mounted) _notify(apiErrorMessage(error));
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _uploading = false;
        });
      }
    }
  }

  void _notify(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: _busy ? null : _pickAndUpload,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 48),
            foregroundColor: AppColors.plum,
            disabledForegroundColor: AppColors.inkMuted,
            backgroundColor: AppColors.surface,
            side: const BorderSide(color: AppColors.line),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
          ),
          icon: _uploading
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.plum,
                  ),
                )
              : const Icon(Icons.upload_rounded, size: 18),
          label: Text(_uploading ? 'Yükleniyor…' : 'Görsel yükle'),
        ),
        const SizedBox(height: AppSpace.xs),
        Text(
          'JPG, PNG veya WebP, en fazla 2 MB',
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: AppColors.inkMuted),
        ),
      ],
    );
  }
}
