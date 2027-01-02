import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_version.dart';
import '../../../core/config/env.dart';
import '../data/create_repository_native.dart'
    if (dart.library.js_interop) '../data/create_repository_web.dart';
import '../data/fake_update_repository.dart';
import '../domain/app_update.dart';
import '../domain/update_repository.dart';

final updateRepositoryProvider = Provider<UpdateRepository>((ref) {
  if (Env.useFakeApi) return const FakeUpdateRepository();
  // API istemcisinden ayri: oturum token'i baska sunucuya gitmez.
  final dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 30),
  ));
  ref.onDispose(dio.close);
  return createUpdateRepository(dio);
});

enum UpdatePhase {
  idle,
  checking,
  upToDate,
  noRelease,
  available,
  downloading,

  /// Paket dogrulandi; kurulum ekrani acildi veya acilabilir.
  ready,

  /// Paket hazir ama Android kurulum izni istiyor.
  needsPermission,
}

class UpdateState {
  const UpdateState(this.phase, {this.release, this.progress = 0, this.error});

  final UpdatePhase phase;
  final AppRelease? release;
  final double progress;

  /// Son islemin hatasi; [phase] donulen adimdir, yeniden denenebilir.
  final String? error;

  bool get busy =>
      phase == UpdatePhase.checking || phase == UpdatePhase.downloading;
}

/// Ekran kapaninca sifirlanir ve suren indirme iptal edilir.
final updateControllerProvider =
    NotifierProvider.autoDispose<UpdateController, UpdateState>(
        UpdateController.new);

class UpdateController extends AutoDisposeNotifier<UpdateState> {
  Completer<void>? _cancel;
  String? _path;
  bool _disposed = false;

  UpdateRepository get _repository => ref.read(updateRepositoryProvider);

  bool get needsDownload => _repository.needsDownload;

  @override
  UpdateState build() {
    ref.watch(updateRepositoryProvider);
    ref.onDispose(() {
      _disposed = true;
      cancel();
    });
    return const UpdateState(UpdatePhase.idle);
  }

  Future<void> check() async {
    if (state.busy) return;
    state = const UpdateState(UpdatePhase.checking);
    try {
      final release = await _repository.latest();
      _set(release == null
          ? const UpdateState(UpdatePhase.noRelease)
          : release.buildNumber > appBuildNumber
              ? UpdateState(UpdatePhase.available, release: release)
              : const UpdateState(UpdatePhase.upToDate));
    } on UpdateException catch (e) {
      _set(UpdateState(UpdatePhase.idle, error: e.message));
    }
  }

  /// Indirir (gerekiyorsa), dogrular ve kurulum ekranini acar.
  Future<void> update() async {
    final release = state.release;
    if (release == null || state.busy) return;
    final cancel = _cancel = Completer<void>();
    state = UpdateState(UpdatePhase.downloading, release: release);
    try {
      _path = await _repository.download(
        release,
        onProgress: (progress) => _progress(release, progress),
        cancelled: cancel.future,
      );
    } on UpdateCancelled {
      return _set(UpdateState(UpdatePhase.available, release: release));
    } on UpdateException catch (e) {
      return _set(UpdateState(UpdatePhase.available,
          release: release, error: e.message));
    } finally {
      _cancel = null;
    }
    if (_disposed) return;
    await install();
  }

  Future<void> install() async {
    final (release, path) = (state.release, _path);
    if (release == null || path == null) return;
    try {
      await _repository.install(path);
      _set(UpdateState(UpdatePhase.ready, release: release));
    } on InstallPermissionRequired {
      _set(UpdateState(UpdatePhase.needsPermission, release: release));
    } on UpdateException catch (e) {
      _set(UpdateState(UpdatePhase.available,
          release: release, error: e.message));
    }
  }

  Future<void> openInstallSettings() async {
    try {
      await _repository.openInstallSettings();
    } on UpdateException catch (e) {
      _set(UpdateState(state.phase, release: state.release, error: e.message));
    }
  }

  void cancel() {
    final cancel = _cancel;
    if (cancel != null && !cancel.isCompleted) cancel.complete();
  }

  /// Her veri parcasinda degil, yuzde degisince yeniden cizilir.
  void _progress(AppRelease release, double progress) {
    if ((progress * 100).floor() == (state.progress * 100).floor()) return;
    _set(UpdateState(UpdatePhase.downloading,
        release: release, progress: progress));
  }

  void _set(UpdateState next) {
    if (!_disposed) state = next;
  }
}
