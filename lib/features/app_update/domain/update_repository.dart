import 'app_update.dart';

abstract interface class UpdateRepository {
  /// false (web): indirme yoktur, [install] sayfayi yeniler.
  bool get needsDownload;

  /// Yayindaki son surum; hic yayin yoksa null. Hatada [UpdateException].
  Future<AppRelease?> latest();

  /// Paketi indirir ve boyutu ile ozetini dogrular. Daha once dogrulanmis
  /// dosya varsa yeniden indirmez. [onProgress] 0-1 arasidir. Iptalde
  /// [UpdateCancelled], diger hatalarda [UpdateException].
  Future<String> download(
    AppRelease release, {
    required void Function(double progress) onProgress,
    required Future<void> cancelled,
  });

  /// Android'in kurulum ekranini acar; son onay kullanicidadir. Izin yoksa
  /// [InstallPermissionRequired], paket guvenilmezse [UpdateException].
  Future<void> install(String path);

  Future<void> openInstallSettings();
}
