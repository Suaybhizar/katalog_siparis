import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Adet girisi: [-] [ 72 ] [+]. Satis adet bazindadir (D-044).
class QuantityStepper extends StatefulWidget {
  const QuantityStepper({
    super.key,
    required this.quantity,
    required this.onChanged,
    this.liveInput = false,
  });

  final int quantity;

  /// 0 gelirse satir silinir.
  final ValueChanged<int> onChanged;

  /// true: yazarken de bildirir (bos alan 0). Yanindaki dugme yazilan adedi
  /// kullaniyorsa gerekir; dugmeye dokunmak alanin odagini kaldirmaz.
  final bool liveInput;

  @override
  State<QuantityStepper> createState() => _QuantityStepperState();
}

class _QuantityStepperState extends State<QuantityStepper> {
  late final TextEditingController _controller =
      TextEditingController(text: '${widget.quantity}');
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _commit();
    });
  }

  @override
  void didUpdateWidget(QuantityStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Disaridan (+/- veya baska ekran) gelen degisikligi yansit,
    // ama kullanici yazarken metni ezme.
    if (!_focus.hasFocus && _controller.text != '${widget.quantity}') {
      _controller.text = '${widget.quantity}';
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _commit() {
    final value = int.tryParse(_controller.text);
    if (value == null) {
      _controller.text = '${widget.quantity}';
      return;
    }
    if (value != widget.quantity) widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton.outlined(
              tooltip: 'Bir adet azalt',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.remove, size: 18),
              onPressed: () => widget.onChanged(widget.quantity - 1),
            ),
            SizedBox(
              width: 72,
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(5),
                ],
                decoration: const InputDecoration(
                  isDense: true,
                  border: OutlineInputBorder(),
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                ),
                onChanged: widget.liveInput
                    ? (text) => widget.onChanged(int.tryParse(text) ?? 0)
                    : null,
                onSubmitted: (_) => _commit(),
              ),
            ),
            IconButton.outlined(
              tooltip: 'Bir adet artır',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.add, size: 18),
              onPressed: () => widget.onChanged(widget.quantity + 1),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text('adet', style: theme.textTheme.labelSmall),
        ),
      ],
    );
  }
}
