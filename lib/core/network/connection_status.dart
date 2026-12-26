import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';
import 'api_error.dart';

/// Sunucuya ulasilabiliyor mu diye bakan istek. Yanit (401 dahil) gelmesi
/// yeterlidir. Testlerde degistirilir.
final connectionProbeProvider = Provider<Future<void> Function()>(
    (ref) => () => ref.read(dioProvider).get<void>('/auth/me'));

/// Sunucuya ulasilabiliyor mu (true: evet)? Cihazin Wi-Fi durumuna degil
/// gercek isteklerin sonucuna bakar: baglanti hatasi alinca false, herhangi
/// bir yanit gelince true olur. Kapaliyken aralikla yoklanir.
class ConnectionController extends Notifier<bool> {
  static const probeInterval = Duration(seconds: 30);

  /// Tek bir zaman asimi yuzunden kullanici uzun sure cevrimdisi kalmasin.
  static const firstProbeDelay = Duration(seconds: 3);

  Timer? _timer;
  Future<void>? _checking;

  @override
  bool build() {
    ref.onDispose(() => _timer?.cancel());
    return true;
  }

  void reportOffline() {
    if (!state) return;
    state = false;
    _schedule(firstProbeDelay);
  }

  void reportOnline() {
    _timer?.cancel();
    if (!state) state = true;
  }

  /// Baglantiyi simdi yoklar (uygulama one gelince, "Tekrar dene").
  Future<void> check() =>
      _checking ??= _check().whenComplete(() => _checking = null);

  Future<void> _check() async {
    _timer?.cancel();
    try {
      await ref.read(connectionProbeProvider)();
      reportOnline();
    } catch (error) {
      if (!isConnectionError(error)) return reportOnline();
      state = false;
      _schedule(probeInterval);
    }
  }

  void _schedule(Duration delay) {
    _timer?.cancel();
    _timer = Timer(delay, check);
  }
}

final connectionProvider =
    NotifierProvider<ConnectionController, bool>(ConnectionController.new);

/// Her istegin sonucunu [ConnectionController]'a bildirir.
class ConnectionInterceptor extends Interceptor {
  ConnectionInterceptor({required this.onOnline, required this.onOffline});

  final void Function() onOnline;
  final void Function() onOffline;

  @override
  void onResponse(
      Response<dynamic> response, ResponseInterceptorHandler handler) {
    onOnline();
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (isConnectionError(err)) {
      onOffline();
    } else if (err.response != null) {
      onOnline();
    }
    handler.next(err);
  }
}
