import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/formatting/istanbul_time.dart';
import '../../../core/network/connection_status.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../auth/application/auth_controller.dart' show clockProvider;
import '../application/offline_sync.dart';

/// Baglanti yokken sekmelerin ustunde duran serit: gorulen fiyatlarin tarihi.
/// Baglanti varken yer kaplamaz.
class OfflineBannerHost extends ConsumerWidget {
  const OfflineBannerHost({super.key, required this.child});

  /// Bundan eski veri uyari rengiyle gosterilir.
  static const staleAfter = Duration(days: 7);

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(offlineSyncProvider);
    final offline = sync.supported && !ref.watch(connectionProvider);
    final at = sync.syncedAt;
    final stale =
        at == null || ref.read(clockProvider)().difference(at) > staleAfter;
    final color = stale
        ? Theme.of(context).colorScheme.errorContainer
        : AppColors.plumSoft;

    // Agac yapisi hep ayni: serit acilip kapaninca sekmelerin durumu kalir.
    return Column(
      children: [
        if (offline)
          Semantics(
            liveRegion: true,
            child: Material(
              color: color,
              child: SafeArea(
                bottom: false,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  // Dar ekranda veya buyuk yazida dugme alt satira gecer.
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.cloud_off_rounded, size: 18),
                          const SizedBox(width: AppSpace.sm),
                          Flexible(
                            child: Text(
                              at == null
                                  ? 'Çevrimdışı · cihazda katalog yok'
                                  : 'Çevrimdışı · fiyatlar '
                                      '${formatIstanbulDateTime(at)} tarihli',
                            ),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: () =>
                            ref.read(connectionProvider.notifier).check(),
                        child: const Text('Yeniden dene'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        Expanded(
          key: const ValueKey('icerik'),
          // Ust bosluk seritte kullanildi; altindaki AppBar tekrar birakmasin.
          child: MediaQuery.removePadding(
            context: context,
            removeTop: offline,
            child: child,
          ),
        ),
      ],
    );
  }
}
