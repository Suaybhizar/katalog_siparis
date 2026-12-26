import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_zxing/scanner.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/platform_settings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import 'camera_problem_view.dart';

/// Kamera gorunumu; okunan her metin icin cagirir (ayni barkod tekrar tekrar
/// gelir, elemesi ekranda).
typedef BarcodeCameraBuilder = Widget Function(ValueChanged<String> onRead);

/// Kamera yalnizca Android'de; web'de barkod elle girilir (D-049). Null ise
/// ekran kamerasiz calisir. Testlerde sahtesi verilir.
///
/// Okuma paketi (flutter_zxing) yalnizca bu dosyada kullanilir.
final barcodeCameraProvider = Provider<BarcodeCameraBuilder?>((ref) {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
  return (onRead) => BarcodeCamera(onRead: onRead);
});

/// Izin ilk acilista istenir. Arka plana gecince kamera kapanir, donunce
/// (izin ayarlardan acildiysa da) paket yeniden baslatir.
class BarcodeCamera extends ConsumerStatefulWidget {
  const BarcodeCamera({super.key, required this.onRead});

  final ValueChanged<String> onRead;

  @override
  ConsumerState<BarcodeCamera> createState() => _BarcodeCameraState();
}

class _BarcodeCameraState extends ConsumerState<BarcodeCamera> {
  // Her karedeki okuma bildirilir: paketin kendi elemesi, urun karti acikken
  // gorulen barkodu kart kapandiktan sonra bildirmezdi. Eleme ScanGate'te.
  final _controller = ScannerController(
    formats: const {
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.code128,
      BarcodeFormat.itf,
    },
    detection: DetectionMode.continuous,
    // Urun barkodlari enlidir; varsayilan cerceve kare.
    scanWindow: const ScanWindow.centered(width: 0.9, aspectRatio: 1.8),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static CameraProblem _problemOf(ScannerException error) => switch (error) {
        CameraPermissionException() => CameraProblem.permission,
        CameraInUseException() => CameraProblem.inUse,
        CameraNotFoundException() ||
        CameraUnsupportedException() =>
          CameraProblem.missing,
        CameraFailureException() => CameraProblem.failed,
      };

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        BarcodeScanner(
          controller: _controller,
          onDetect: (capture) => widget.onRead(capture.barcode.text),
          placeholderBuilder: (context) => const ColoredBox(
            color: AppColors.ink,
            child: Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
          ),
          errorBuilder: (context, error) => CameraProblemView(
            problem: _problemOf(error),
            onRetry: () => unawaited(_controller.start()),
            onOpenSettings: () =>
                unawaited(ref.read(openAppSettingsProvider)()),
          ),
        ),
        Positioned(
          right: AppSpace.sm,
          bottom: AppSpace.sm,
          child: ValueListenableBuilder(
            valueListenable: _controller,
            builder: (context, state, _) {
              if (!state.isScanning || state.torch == TorchState.unavailable) {
                return const SizedBox.shrink();
              }
              final on = state.torch == TorchState.on;
              return IconButton.filled(
                tooltip: on ? 'Işığı kapat' : 'Işığı aç',
                onPressed: () => unawaited(_controller.toggleTorch()),
                icon:
                    Icon(on ? Icons.flash_off_rounded : Icons.flash_on_rounded),
              );
            },
          ),
        ),
      ],
    );
  }
}
