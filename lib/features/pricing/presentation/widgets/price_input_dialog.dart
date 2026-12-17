import 'package:material_ui/material_ui.dart';

import '../../../../core/formatting/money_input.dart';
import '../../../../core/formatting/price_format.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/price_list.dart';

/// Fiyat diyaloğunun sonucu: yeni fiyat veya fiyatin kaldirilmasi.
sealed class PriceDialogResult {
  const PriceDialogResult();
}

final class PriceSaved extends PriceDialogResult {
  const PriceSaved(this.priceKurus);

  final int priceKurus;
}

final class PriceRemoved extends PriceDialogResult {
  const PriceRemoved();
}

/// Bir urunun fiyatini (KDV haric) sorar. Tutar Turkce bicimde yazilir
/// ("1.234,56") ve kurusa cevrilir; double kullanilmaz. [removeLabel]
/// verilirse fiyati kaldirma dugmesi de gorunur; [basePriceKurus]
/// verilirse urunun temel fiyati gosterilir.
Future<PriceDialogResult?> showPriceDialog(
  BuildContext context, {
  required String productName,
  required String details,
  int? basePriceKurus,
  int? currentKurus,
  String? removeLabel,
}) =>
    showDialog<PriceDialogResult>(
      context: context,
      builder: (context) => _PriceDialog(
        productName: productName,
        details: details,
        basePriceKurus: basePriceKurus,
        currentKurus: currentKurus,
        removeLabel: removeLabel,
      ),
    );

class _PriceDialog extends StatefulWidget {
  const _PriceDialog({
    required this.productName,
    required this.details,
    required this.basePriceKurus,
    required this.currentKurus,
    required this.removeLabel,
  });

  final String productName;
  final String details;
  final int? basePriceKurus;
  final int? currentKurus;
  final String? removeLabel;

  @override
  State<_PriceDialog> createState() => _PriceDialogState();
}

class _PriceDialogState extends State<_PriceDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _price = TextEditingController(
    text: widget.currentKurus == null
        ? ''
        : formatMoneyInput(widget.currentKurus!),
  );

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.pop(context, PriceSaved(parseMoneyInput(_price.text)!));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.productName),
      content: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 280, maxWidth: 420),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.details,
                style: const TextStyle(color: AppColors.inkMuted),
              ),
              if (widget.basePriceKurus case final base?) ...[
                const SizedBox(height: 4),
                Text(
                  'Temel fiyat: ${formatKurusExVat(base)}',
                  style: const TextStyle(color: AppColors.inkMuted),
                ),
              ],
              const SizedBox(height: 16),
              TextFormField(
                controller: _price,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Fiyat (KDV hariç)',
                  prefixText: '₺ ',
                  hintText: '1.234,56',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => PricingRules.price(parseMoneyInput(v ?? '')),
                onFieldSubmitted: (_) => _save(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.removeLabel != null)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            onPressed: () => Navigator.pop(context, const PriceRemoved()),
            child: Text(widget.removeLabel!),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Vazgeç'),
        ),
        FilledButton(onPressed: _save, child: const Text('Kaydet')),
      ],
    );
  }
}
