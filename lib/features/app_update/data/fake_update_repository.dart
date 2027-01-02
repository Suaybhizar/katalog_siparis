import '../../../core/config/app_version.dart';
import '../domain/app_update.dart';
import '../domain/update_repository.dart';

/// Ornek veri modu: ekran denenebilsin diye uydurma bir yeni surum.
class FakeUpdateRepository implements UpdateRepository {
  const FakeUpdateRepository({this.step = const Duration(milliseconds: 200)});

  final Duration step;

  @override
  bool get needsDownload => true;

  @override
  Future<AppRelease?> latest() async => const AppRelease(
        version: '99.0.0',
        buildNumber: appBuildNumber + 1,
        size: 48 * 1024 * 1024,
        notes: ['Örnek veri: gerçek bir güncelleme değildir.'],
      );

  @override
  Future<String> download(
    AppRelease release, {
    required void Function(double progress) onProgress,
    required Future<void> cancelled,
  }) async {
    var stopped = false;
    cancelled.then((_) => stopped = true).ignore();
    for (var i = 1; i <= 10; i++) {
      await Future<void>.delayed(step);
      if (stopped) throw const UpdateCancelled();
      onProgress(i / 10);
    }
    return 'ornek.apk';
  }

  @override
  Future<void> install(String path) async =>
      throw const UpdateException('Örnek veri modunda kurulum yapılmaz.');

  @override
  Future<void> openInstallSettings() async {}
}
