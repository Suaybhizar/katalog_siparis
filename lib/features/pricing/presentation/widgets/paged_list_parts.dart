import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_error.dart';
import '../../application/pricing_providers.dart';

/// Sayfali listenin arama alani. Arama sunucuda: yazma [debounce] kadar
/// durunca [provider] guncellenir; Enter veya temizle beklemeden uygular.
class PagedSearchField extends ConsumerStatefulWidget {
  const PagedSearchField({
    super.key,
    required this.provider,
    required this.hint,
  });

  static const debounce = Duration(milliseconds: 300);

  final AutoDisposeStateProvider<String> provider;
  final String hint;

  @override
  ConsumerState<PagedSearchField> createState() => _PagedSearchFieldState();
}

class _PagedSearchFieldState extends ConsumerState<PagedSearchField> {
  late final _controller =
      TextEditingController(text: ref.read(widget.provider));
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    setState(() {}); // temizle dugmesi
    _debounce?.cancel();
    _debounce = Timer(PagedSearchField.debounce, () => _apply(value));
  }

  void _apply(String value) {
    _debounce?.cancel();
    if (!mounted) return;
    ref.read(widget.provider.notifier).state = value;
  }

  void _clear() {
    _controller.clear();
    setState(() {});
    _apply('');
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      onChanged: _onChanged,
      onSubmitted: _apply,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        border: const OutlineInputBorder(),
        isDense: true,
        prefixIcon: const Icon(Icons.search),
        hintText: widget.hint,
        suffixIcon: _controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Aramayı temizle',
                icon: const Icon(Icons.close),
                onPressed: _clear,
              ),
      ),
    );
  }
}

/// Liste sonu: sonraki sayfa yukleniyor, yuklenemedi (tekrar dene) veya bos.
class LoadMoreFooter extends StatelessWidget {
  const LoadMoreFooter({
    super.key,
    required this.state,
    required this.errorLabel,
    required this.onRetry,
  });

  final PagedState<Object?> state;
  final String errorLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (state.loadingMore) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(
          child: SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }
    if (state.loadMoreError case final error?) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text('$errorLabel ${apiErrorMessage(error)}',
                textAlign: TextAlign.center),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Tekrar dene'),
              onPressed: onRetry,
            ),
          ],
        ),
      );
    }
    return const SizedBox(height: 16);
  }
}
