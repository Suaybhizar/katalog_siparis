import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/excel/excel_download_button.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/app_colors.dart';
import '../../pricing/application/pricing_providers.dart';
import '../application/excel_files.dart';
import '../application/import_providers.dart';
import '../domain/import_job.dart';

/// Tur ve liste secimi, sablon, dosya secimi ve yukleme.
class ImportForm extends ConsumerStatefulWidget {
  const ImportForm({super.key});

  @override
  ConsumerState<ImportForm> createState() => _ImportFormState();
}

/// Sekme degisince secilen dosya kaybolmasin diye canli tutulur.
class _ImportFormState extends ConsumerState<ImportForm>
    with AutomaticKeepAliveClientMixin {
  ImportType _type = ImportType.product;
  int? _priceListId;
  ExcelFile? _file;
  String? _fileError;
  bool _picking = false;

  @override
  bool get wantKeepAlive => true;

  Future<void> _pick() async {
    if (_picking) return;
    setState(() => _picking = true);
    ExcelFile? file;
    String? error;
    try {
      file = await ref.read(excelPickerProvider)();
      error = file?.validate();
    } catch (_) {
      error = 'Dosya açılamadı, tekrar deneyin.';
    }
    if (!mounted) return;
    setState(() {
      _picking = false;
      if (file == null && error == null) return; // vazgecildi
      _fileError = error;
      _file = error == null ? file : null;
    });
    if (file != null) ref.read(importUploadProvider.notifier).clearError();
  }

  Future<void> _upload() async {
    final file = _file;
    final listId = _type == ImportType.price ? _priceListId : null;
    if (file == null || (_type == ImportType.price && listId == null)) return;
    final job = await ref
        .read(importUploadProvider.notifier)
        .upload(file, priceListId: listId);
    if (!mounted) return;
    // Dosya duzeltildiyse yeniden secilmeli: icerigi secildigi anda okundu.
    if (job != null || ref.read(importUploadProvider).fileRejected) {
      setState(() => _file = null);
    }
    if (job != null && _isVisible) context.go('/admin/imports/${job.id}');
  }

  /// Kullanici bu sirada baska ekrana veya sekmeye gectiyse yonlendirilmez.
  bool get _isVisible =>
      (ModalRoute.of(context)?.isCurrent ?? true) &&
      TickerMode.valuesOf(context).enabled;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final upload = ref.watch(importUploadProvider);
    final locked = upload.running;
    final isPrice = _type == ImportType.price;
    final canUpload =
        !locked && _file != null && (!isPrice || _priceListId != null);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        if (ref.watch(importUsesSampleDataProvider)) ...[
          const _Notice(
            'Örnek veri modu: dosya okunmaz, her yüklemede aynı örnek sonuç '
            'gösterilir ve katalog değişmez.',
          ),
          const SizedBox(height: 16),
        ],
        SegmentedButton<ImportType>(
          segments: const [
            ButtonSegment(value: ImportType.product, label: Text('Ürün aktar')),
            ButtonSegment(value: ImportType.price, label: Text('Fiyat aktar')),
          ],
          selected: {_type},
          onSelectionChanged: locked
              ? null
              : (s) {
                  ref.read(importUploadProvider.notifier).clearError();
                  setState(() {
                    _type = s.single;
                    // Iki turun sutunlari farkli: dosya yeniden secilir.
                    _file = null;
                    _fileError = null;
                  });
                },
        ),
        const SizedBox(height: 12),
        Text(
          isPrice
              ? 'Seçtiğiniz listeye fiyat yazar. Dosyada olmayan ürünlerin '
                  'fiyatı değişmez. Genel fiyat için "Ürün aktar" kullanın.'
              : 'Kayıtlı barkodlar güncellenir, yenileri eklenir. Marka ve '
                  'kategori önceden kayıtlı olmalıdır.',
          style: const TextStyle(color: AppColors.inkMuted),
        ),
        if (isPrice) ...[
          const SizedBox(height: 16),
          _PriceListField(
            value: _priceListId,
            enabled: !locked,
            onChanged: (v) => setState(() => _priceListId = v),
          ),
        ],
        const SizedBox(height: 16),
        ExcelDownloadButton(
          key: ValueKey(_type),
          label: 'Şablonu indir',
          fileName: isPrice ? 'fiyat-sablonu.xlsx' : 'urun-sablonu.xlsx',
          download: () =>
              ref.read(importRepositoryProvider).downloadTemplate(_type),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: locked || _picking ? null : _pick,
          icon: const Icon(Icons.attach_file_rounded),
          label: Text(_file?.name ?? 'Excel dosyası seç',
              maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
        const SizedBox(height: 6),
        const Text(
          '.xlsx, en fazla 5 MB ve 5.000 satır. Fiyatlar KDV hariç.',
          style: TextStyle(color: AppColors.inkMuted, fontSize: 12),
        ),
        if (_fileError ?? upload.error case final error?) ...[
          const SizedBox(height: 12),
          Text(error, style: const TextStyle(color: AppColors.error)),
        ],
        const SizedBox(height: 20),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: canUpload ? _upload : null,
          icon: const Icon(Icons.upload_rounded),
          label: Text(locked ? 'Aktarılıyor…' : 'Aktarımı başlat'),
        ),
        if (locked) ...[
          const SizedBox(height: 16),
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
          Text(
            '${upload.fileName} aktarılıyor. Büyük dosyalar birkaç dakika '
            'sürebilir; uygulamayı kapatmayın.',
            style: const TextStyle(color: AppColors.inkMuted),
          ),
        ],
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.champagneSoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(padding: const EdgeInsets.all(12), child: Text(text)),
      );
}

class _PriceListField extends ConsumerWidget {
  const _PriceListField({
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final int? value;
  final bool enabled;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const decoration = InputDecoration(
      labelText: 'Fiyat listesi',
      border: OutlineInputBorder(),
      errorMaxLines: 3,
    );
    final lists = ref.watch(priceListsProvider);
    final items = lists.valueOrNull;
    if (items == null) {
      if (lists.hasError) {
        return InputDecorator(
          decoration: decoration.copyWith(
            errorText: 'Fiyat listeleri yüklenemedi: '
                '${apiErrorMessage(lists.error!)}',
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => ref.invalidate(priceListsProvider),
              child: const Text('Tekrar dene'),
            ),
          ),
        );
      }
      return const InputDecorator(
        decoration: decoration,
        child: LinearProgressIndicator(minHeight: 2),
      );
    }
    // Secili liste arada silindiyse alan bastan kurulur.
    final missing = value != null && !items.any((l) => l.id == value);
    return DropdownButtonFormField<int>(
      key: ValueKey(missing),
      initialValue: missing ? null : value,
      isExpanded: true,
      decoration: decoration,
      items: [
        for (final l in items)
          DropdownMenuItem(
            value: l.id,
            child: Text(l.name, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: enabled ? onChanged : null,
    );
  }
}
