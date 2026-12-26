import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/application/auth_controller.dart';
import '../config/env.dart';
import '../database/app_database_provider.dart';
import 'auth_interceptor.dart';
import 'connection_status.dart';

/// Uygulamanin API istemcisi: token ekler, 401'de bir kez yeniler.
/// /auth uclari ayri istemciyi kullanir (authDioProvider).
final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: Env.apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      headers: {'Accept': 'application/json'},
    ),
  );
  dio.interceptors.add(AuthInterceptor(
    dio: dio,
    readAccessToken: () async =>
        ref.read(authControllerProvider).valueOrNull?.accessToken,
    refreshAccessToken: () =>
        ref.read(authControllerProvider.notifier).refreshTokens(),
  ));
  // Yalnizca cevrimdisi veri olan platformda; web'de durum hep "bagli" kalir.
  if (ref.watch(appDatabaseProvider) != null) {
    dio.interceptors.add(ConnectionInterceptor(
      onOnline: () => ref.read(connectionProvider.notifier).reportOnline(),
      onOffline: () => ref.read(connectionProvider.notifier).reportOffline(),
    ));
  }
  ref.onDispose(dio.close);
  return dio;
});
