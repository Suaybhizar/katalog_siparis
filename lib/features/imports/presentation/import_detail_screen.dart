import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/formatting/istanbul_time.dart';
import '../../../core/excel/excel_download_button.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/status_view.dart';
import '../application/import_providers.dart';
import '../domain/import_job.dart';
import 'import_labels.dart';

/// Bir aktarimin sonucu: sayilar, hatali satirlar ve hata raporu.
class ImportDetailScreen extends ConsumerWidget {
  const ImportDetailScreen({super.key, required this.importId});

  final int importId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = importJobProvider(importId);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Aktarım sonucu'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(provider),
          ),
        ],
      ),
      body: ref.watch(provider).when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => StatusView(
              icon: Icons.error_outline_rounded,
              title: 'Aktarım açılamadı',
              message: apiErrorMessage(error),
              actionLabel: 'Tekrar dene',
              onAction: () => ref.invalidate(provider),
            ),
            data: (job) => _Result(job: job),
          ),
    );
  }
}

class _Result extends ConsumerWidget {
  const _Result({required this.job});

  final ImportJob job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = job.rejectedRows - job.rejected.length;
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(job.status.icon, color: job.status.color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(job.status.label,
                  style: Theme.of(context).textTheme.titleLarge),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          [
            job.fileName,
            '${job.type.label} · ${formatIstanbulDateTime(job.createdAt)}',
            if (job.priceListName case final name?) 'Fiyat listesi: $name',
          ].join('\n'),
          style: const TextStyle(color: AppColors.inkMuted),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Count('Toplam', job.totalRows),
            _Count('Eklenen', job.added),
            _Count('Güncellenen', job.updated),
            if (job.restored > 0) _Count('Geri getirilen', job.restored),
            _Count('Hatalı', job.rejectedRows),
          ],
        ),
        if (job.status == ImportStatus.failed) ...[
          const SizedBox(height: 16),
          Text(
            '${job.unprocessedRows} satır işlenmedi. Yazılan satırlar '
            'kayıtlı; aynı dosyayı yeniden yükleyebilirsiniz.',
            style: const TextStyle(color: AppColors.error),
          ),
        ],
        if (job.rejectedRows > 0) ...[
          const SizedBox(height: 24),
          Text('Hatalı satırlar',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          const Text(
            'Bu satırlar aktarılmadı. Raporu indirip düzeltin ve aynı dosyayı '
            'yeniden yükleyin.',
            style: TextStyle(color: AppColors.inkMuted),
          ),
          const SizedBox(height: 12),
          ExcelDownloadButton(
            label: 'Hata raporunu indir',
            fileName: 'aktarim-${job.id}-hatalar.xlsx',
            download: () =>
                ref.read(importRepositoryProvider).downloadErrors(job.id),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 840),
        child: ListView.builder(
          padding: const EdgeInsets.all(24),
          itemCount: job.rejected.length + 2,
          itemBuilder: (context, index) {
            if (index == 0) return header;
            if (index <= job.rejected.length) {
              return _RejectedTile(row: job.rejected[index - 1]);
            }
            return hidden > 0
                ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text('$hidden hatalı satır daha var; tamamı '
                        'raporda.'),
                  )
                : const SizedBox.shrink();
          },
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.label, this.value);

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Chip(
        label: Text('$label: $value'),
        backgroundColor: AppColors.sunken,
      );
}

class _RejectedTile extends StatelessWidget {
  const _RejectedTile({required this.row});

  final RejectedRow row;

  @override
  Widget build(BuildContext context) {
    final barcode = row.values.firstOrNull ?? '';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
          barcode.isEmpty ? 'Satır ${row.row}' : 'Satır ${row.row} · $barcode'),
      subtitle: Text([
        for (final e in row.errors)
          e.column == null ? e.message : '${e.column}: ${e.message}',
      ].join('\n')),
    );
  }
}
