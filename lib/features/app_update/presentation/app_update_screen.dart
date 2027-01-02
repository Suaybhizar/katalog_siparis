import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_version.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../application/update_controller.dart';
import '../domain/app_update.dart';

/// "Uygulama guncelle": tum roller ve giris yapmamis kullanici acar.
class AppUpdateScreen extends ConsumerWidget {
  const AppUpdateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(updateControllerProvider);
    final controller = ref.read(updateControllerProvider.notifier);
    final textTheme = Theme.of(context).textTheme;
    final release = state.release;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Uygulama güncelle'),
        // Adres cubugundan dogrudan acildiysa geri dugmesi olmaz.
        leading: context.canPop()
            ? null
            : IconButton(
                tooltip: 'Ana sayfa',
                icon: const Icon(Icons.home_outlined),
                onPressed: () => context.go('/'),
              ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: EdgeInsets.all(constraints.maxWidth >= Breakpoints.medium
                ? AppSpace.xxl
                : AppSpace.xl),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Kurulu sürüm',
                        style: textTheme.labelSmall
                            ?.copyWith(color: AppColors.clay)),
                    const SizedBox(height: AppSpace.xs),
                    Text(appVersionName, style: textTheme.headlineMedium),
                    const SizedBox(height: AppSpace.xl),
                    Semantics(
                      liveRegion: true,
                      child: _Status(
                          state: state,
                          needsDownload: controller.needsDownload),
                    ),
                    if (release != null && release.notes.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.lg),
                      Text('Yenilikler', style: textTheme.titleMedium),
                      const SizedBox(height: AppSpace.sm),
                      for (final note in release.notes)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpace.xs),
                          child: Text('• $note', style: textTheme.bodyMedium),
                        ),
                    ],
                    if (state.error case final error?) ...[
                      const SizedBox(height: AppSpace.lg),
                      Semantics(
                        liveRegion: true,
                        child: Text(error,
                            style: textTheme.bodyMedium
                                ?.copyWith(color: AppColors.error)),
                      ),
                    ],
                    const SizedBox(height: AppSpace.xl),
                    ..._actions(state, controller),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static List<Widget> _actions(UpdateState state, UpdateController controller) {
    Widget primary(String label, VoidCallback? onPressed) => SizedBox(
          height: 52,
          child: FilledButton(onPressed: onPressed, child: Text(label)),
        );
    Widget secondary(String label, VoidCallback onPressed) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.sm),
          child: SizedBox(
            height: 48,
            child: TextButton(onPressed: onPressed, child: Text(label)),
          ),
        );

    return switch (state.phase) {
      UpdatePhase.idle || UpdatePhase.upToDate || UpdatePhase.noRelease => [
          primary('Güncellemeleri kontrol et', controller.check)
        ],
      UpdatePhase.checking => [primary('Kontrol ediliyor…', null)],
      UpdatePhase.available => [
          primary(controller.needsDownload ? 'İndir ve kur' : 'Sayfayı yenile',
              controller.update),
        ],
      UpdatePhase.downloading => [secondary('İptal', controller.cancel)],
      UpdatePhase.ready => [primary('Yeniden kur', controller.install)],
      UpdatePhase.needsPermission => [
          primary('İzin ayarını aç', controller.openInstallSettings),
          secondary('İzin verdim, kur', controller.install),
        ],
    };
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.state, required this.needsDownload});

  final UpdateState state;
  final bool needsDownload;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final release = state.release;
    if (state.phase == UpdatePhase.downloading && needsDownload) {
      final percent = (state.progress * 100).floor();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Sürüm ${release!.version} indiriliyor: %$percent',
              style: textTheme.bodyLarge),
          const SizedBox(height: AppSpace.sm),
          LinearProgressIndicator(
            value: state.progress,
            semanticsLabel: 'İndirme',
          ),
        ],
      );
    }
    return Text(_text(release), style: textTheme.bodyLarge);
  }

  String _text(AppRelease? release) => switch (state.phase) {
        UpdatePhase.idle => 'Yeni sürüm var mı diye kontrol edin.',
        UpdatePhase.checking => 'Yeni sürüm aranıyor…',
        UpdatePhase.upToDate => 'Uygulamanız güncel.',
        UpdatePhase.noRelease => 'Yayınlanmış bir güncelleme yok.',
        UpdatePhase.available ||
        UpdatePhase.downloading =>
          'Yeni sürüm: ${release!.version}${_size(release)}',
        UpdatePhase.ready =>
          'Sürüm ${release!.version} hazır. Android\'in açtığı ekranda '
              '"Güncelle"ye dokunun. Oturumunuz ve bekleyen siparişleriniz '
              'korunur.',
        UpdatePhase.needsPermission =>
          'Android, güncellemeyi kurmak için bir kez izin istiyor. Açılan '
              'sayfada "Bu kaynaktan izin ver"i açıp buraya dönün.',
      };

  static String _size(AppRelease release) =>
      release.size == 0 ? '' : ' (${(release.size / (1024 * 1024)).ceil()} MB)';
}
