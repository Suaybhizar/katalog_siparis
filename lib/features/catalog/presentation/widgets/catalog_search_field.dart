import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../application/catalog_providers.dart';

/// Hap seklinde arama alani; yazi varken temizle dugmesi gosterir.
class CatalogSearchField extends ConsumerStatefulWidget {
  const CatalogSearchField({super.key});

  @override
  ConsumerState<CatalogSearchField> createState() => _CatalogSearchFieldState();
}

class _CatalogSearchFieldState extends ConsumerState<CatalogSearchField> {
  late final TextEditingController _controller =
      TextEditingController(text: ref.read(searchQueryProvider));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _update(String value) {
    ref.read(searchQueryProvider.notifier).state = value;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final pill = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      borderSide: const BorderSide(color: AppColors.line),
    );
    return TextField(
      controller: _controller,
      onChanged: _update,
      textInputAction: TextInputAction.search,
      style: textTheme.bodyLarge,
      decoration: InputDecoration(
        filled: true,
        fillColor: AppColors.surface,
        hintText: 'Ürün adı, marka veya barkod ara',
        hintStyle: textTheme.bodyLarge?.copyWith(color: AppColors.inkFaint),
        prefixIcon: const Padding(
          padding: EdgeInsets.only(left: AppSpace.lg, right: AppSpace.sm),
          child: Icon(Icons.search_rounded, color: AppColors.inkMuted),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 48),
        suffixIcon: _controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Aramayı temizle',
                icon: const Icon(Icons.close_rounded, size: 20),
                color: AppColors.inkMuted,
                onPressed: () {
                  _controller.clear();
                  _update('');
                },
              ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpace.lg,
          vertical: 14,
        ),
        border: pill,
        enabledBorder: pill,
        focusedBorder: pill.copyWith(
          borderSide: const BorderSide(color: AppColors.plum, width: 1.5),
        ),
      ),
    );
  }
}
