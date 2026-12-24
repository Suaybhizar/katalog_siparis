import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/formatting/istanbul_time.dart';
import '../../../core/network/api_error.dart';
import '../../../core/paging/paged_list_parts.dart';
import '../../../core/widgets/status_view.dart';
import '../application/import_providers.dart';
import '../domain/import_job.dart';
import 'import_form.dart';
import 'import_labels.dart';

/// Excel aktarimi: solda yukleme, sagda gecmis; telefonda iki sekme.
/// Yalnizca admin.
class ImportsScreen extends ConsumerWidget {
  const ImportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const title = Text('Excel aktarımı');
    final actions = [
      IconButton(
        tooltip: 'Geçmişi yenile',
        icon: const Icon(Icons.refresh_rounded),
        onPressed: () => ref.invalidate(importJobsProvider),
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 840) {
          return Scaffold(
            appBar: AppBar(title: title, actions: actions),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: ImportForm()),
                    VerticalDivider(width: 1),
                    Expanded(child: _History()),
                  ],
                ),
              ),
            ),
          );
        }
        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: title,
              actions: actions,
              bottom: const TabBar(
                tabs: [Tab(text: 'Yükle'), Tab(text: 'Geçmiş')],
              ),
            ),
            body: const TabBarView(children: [ImportForm(), _History()]),
          ),
        );
      },
    );
  }
}

class _History extends ConsumerWidget {
  const _History();

  static const _prefetchDistance = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(importJobsProvider);
    return state.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => StatusView(
        icon: Icons.cloud_off_rounded,
        title: 'Geçmiş yüklenemedi',
        message: apiErrorMessage(error),
        actionLabel: 'Tekrar dene',
        onAction: () => ref.invalidate(importJobsProvider),
      ),
      data: (data) {
        if (data.items.isEmpty) {
          return const StatusView(
            icon: Icons.history,
            title: 'Henüz aktarım yok',
            message: 'Yüklediğiniz dosyaların sonucu burada görünür.',
          );
        }
        final notifier = ref.read(importJobsProvider.notifier);
        return ListView.separated(
          itemCount: data.items.length + 1,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, index) {
            if (index == data.items.length) {
              return LoadMoreFooter(
                state: data,
                errorLabel: 'Diğer aktarımlar yüklenemedi.',
                onRetry: notifier.loadMore,
              );
            }
            if (data.hasMore &&
                data.loadMoreError == null &&
                index >= data.items.length - _prefetchDistance) {
              // Build sirasinda durum degistirilmez.
              Future.microtask(notifier.loadMore);
            }
            return _JobTile(job: data.items[index]);
          },
        );
      },
    );
  }
}

class _JobTile extends StatelessWidget {
  const _JobTile({required this.job});

  final ImportJobSummary job;

  @override
  Widget build(BuildContext context) => ListTile(
        key: ValueKey(job.id),
        leading: Icon(job.status.icon, color: job.status.color),
        title: Text(job.fileName, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${job.type.label} · ${formatIstanbulDateTime(job.createdAt)}\n'
          '${job.status.label} · ${job.successRows}/${job.totalRows} satır',
        ),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.go('/admin/imports/${job.id}'),
      );
}
