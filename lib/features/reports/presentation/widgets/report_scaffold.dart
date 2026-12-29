import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/excel/excel_download_button.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/status_view.dart';

/// Rapor ekranlarının ortak iskeleti: üstte filtreler, altında yükleme, hata,
/// boş durum veya rapor. Yeni aralık yüklenirken eski rapor ekranda kalır.
class ReportScaffold<T> extends StatelessWidget {
  const ReportScaffold({
    super.key,
    required this.title,
    required this.report,
    required this.onReload,
    required this.onRefresh,
    required this.filters,
    required this.excelFileName,
    required this.onDownload,
    required this.isEmpty,
    required this.builder,
  });

  final String title;
  final AsyncValue<T> report;

  /// Yenile ve "Tekrar dene".
  final VoidCallback onReload;

  /// Aşağı çekerek yenileme; yeni veri gelince tamamlanır.
  final Future<void> Function() onRefresh;
  final Widget filters;
  final String excelFileName;

  /// Ekrandaki aralığın Excel dosyası.
  final Future<Uint8List?> Function() onDownload;
  final bool Function(T) isEmpty;
  final Widget Function(T) builder;

  static const _maxWidth = 760.0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          ExcelDownloadButton.icon(
            fileName: excelFileName,
            download: onDownload,
          ),
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: report.isLoading ? null : onReload,
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final padding = constraints.maxWidth >= Breakpoints.medium
              ? AppSpace.xl
              : AppSpace.lg;
          return RefreshIndicator(
            onRefresh: onRefresh,
            child: ListView(
              padding: EdgeInsets.all(padding),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: _maxWidth),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        filters,
                        const SizedBox(height: AppSpace.lg),
                        if (report.isLoading && report.hasValue)
                          const LinearProgressIndicator(minHeight: 2),
                        report.when(
                          skipLoadingOnReload: true,
                          loading: () => const Padding(
                            padding: EdgeInsets.all(AppSpace.xxl),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                          error: (error, _) => StatusView(
                            icon: Icons.cloud_off_rounded,
                            title: 'Rapor yüklenemedi',
                            message: apiErrorMessage(error),
                            actionLabel: 'Tekrar dene',
                            onAction: onReload,
                          ),
                          data: (data) => isEmpty(data)
                              ? const StatusView(
                                  icon: Icons.event_busy_outlined,
                                  title: 'Bu aralıkta sipariş yok',
                                  message: 'Farklı bir tarih aralığı seçin.',
                                )
                              : builder(data),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
