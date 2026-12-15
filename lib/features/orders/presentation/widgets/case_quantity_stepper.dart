import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Koli bazinda adet girisi: [-] [ 3 ] [+]  "3 koli · 72 adet".
/// Toptan satista siparis koli ile verilir; adet koli ici sayidan hesaplanir.
class CaseQuantityStepper extends StatefulWidget {
  const CaseQuantityStepper({
    super.key,
    required this.cases,
    required this.unitsPerCase,
    required this.onChanged,
    this.showUnits = true,
  });

  final int cases;
  final int unitsPerCase;

  /// 0 gelirse satir silinir.
  final ValueChanged<int> onChanged;
  final bool showUnits;

  @override
  State<CaseQuantityStepper> createState() => _CaseQuantityStepperState();
}

class _CaseQuantityStepperState extends State<CaseQuantityStepper> {
  late final TextEditingController _controller =
      TextEditingController(text: '${widget.cases}');
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _commit();
    });
  }

  @override
  void didUpdateWidget(CaseQuantityStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Disaridan (+/- veya baska ekran) gelen degisikligi yansit,
    // ama kullanici yazarken metni ezme.
    if (!_focus.hasFocus && _controller.text != '${widget.cases}') {
      _controller.text = '${widget.cases}';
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
      _controller.text = '${widget.cases}';
      return;
    }
    if (value != widget.cases) widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final units = widget.cases * widget.unitsPerCase;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton.outlined(
              tooltip: 'Bir koli azalt',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.remove, size: 18),
              onPressed: () => widget.onChanged(widget.cases - 1),
            ),
            SizedBox(
              width: 56,
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                decoration: const InputDecoration(
                  isDense: true,
                  border: OutlineInputBorder(),
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                ),
                onSubmitted: (_) => _commit(),
              ),
            ),
            IconButton.outlined(
              tooltip: 'Bir koli artır',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.add, size: 18),
              onPressed: () => widget.onChanged(widget.cases + 1),
            ),
          ],
        ),
        if (widget.showUnits)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              widget.unitsPerCase > 1 ? 'koli · $units adet' : 'adet',
              style: theme.textTheme.labelSmall,
            ),
          ),
      ],
    );
  }
}
