import 'package:material_ui/material_ui.dart';

import '../text/password_rules.dart';

/// Yeni sifre alani: goster/gizle dugmeli, kurali altinda.
class NewPasswordField extends StatefulWidget {
  const NewPasswordField({
    super.key,
    required this.controller,
    required this.enabled,
    this.serverError,
    this.onChanged,
  });

  final TextEditingController controller;
  final bool enabled;
  final String? serverError;
  final VoidCallback? onChanged;

  @override
  State<NewPasswordField> createState() => _NewPasswordFieldState();
}

class _NewPasswordFieldState extends State<NewPasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: widget.controller,
        enabled: widget.enabled,
        obscureText: _obscure,
        autocorrect: false,
        enableSuggestions: false,
        // Tarayici kayitli sifreyi buraya doldurmasin.
        autofillHints: const [AutofillHints.newPassword],
        decoration: InputDecoration(
          labelText: 'Yeni şifre',
          helperText: PasswordRules.hint,
          helperMaxLines: 3,
          errorMaxLines: 3,
          border: const OutlineInputBorder(),
          suffixIcon: IconButton(
            tooltip: _obscure ? 'Şifreyi göster' : 'Şifreyi gizle',
            icon: Icon(_obscure
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined),
            onPressed: () => setState(() => _obscure = !_obscure),
          ),
        ),
        validator: (v) => PasswordRules.validate(v) ?? widget.serverError,
        onChanged: (_) => widget.onChanged?.call(),
      );
}
