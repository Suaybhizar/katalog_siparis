import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/customer_providers.dart';

/// Musteri arama alani. Arama sunucuda yapilir: yazma [debounce] kadar
/// durunca istek gider. Enter veya temizle dugmesi beklemeden uygular.
class CustomerSearchField extends ConsumerStatefulWidget {
  const CustomerSearchField({
    super.key,
    required this.scope,
    this.autofocus = false,
  });

  static const debounce = Duration(milliseconds: 300);

  final CustomerListScope scope;
  final bool autofocus;

  @override
  ConsumerState<CustomerSearchField> createState() =>
      _CustomerSearchFieldState();
}

class _CustomerSearchFieldState extends ConsumerState<CustomerSearchField> {
  late final TextEditingController _controller = TextEditingController(
      text: ref.read(customerSearchQueryProvider(widget.scope)));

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
    _debounce = Timer(CustomerSearchField.debounce, () => _apply(value));
  }

  void _apply(String value) {
    _debounce?.cancel();
    if (!mounted) return;
    ref.read(customerSearchQueryProvider(widget.scope).notifier).state = value;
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
      autofocus: widget.autofocus,
      onChanged: _onChanged,
      onSubmitted: _apply,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        border: const OutlineInputBorder(),
        isDense: true,
        prefixIcon: const Icon(Icons.search),
        hintText: 'Kod, unvan, şehir veya vergi no ara',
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
