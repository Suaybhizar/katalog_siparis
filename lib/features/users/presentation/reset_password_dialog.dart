import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_colors.dart';
import '../application/user_providers.dart';
import '../domain/managed_user.dart';
import '../../../core/widgets/new_password_field.dart';

/// Yeni sifre verir; basariliysa true.
Future<bool> showResetPasswordDialog(
  BuildContext context, {
  required ManagedUser user,
  required bool isSelf,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _ResetPasswordDialog(user: user, isSelf: isSelf),
    ) ??
    false;

class _ResetPasswordDialog extends ConsumerStatefulWidget {
  const _ResetPasswordDialog({required this.user, required this.isSelf});

  final ManagedUser user;
  final bool isSelf;

  @override
  ConsumerState<_ResetPasswordDialog> createState() =>
      _ResetPasswordDialogState();
}

class _ResetPasswordDialogState extends ConsumerState<_ResetPasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(userActionsProvider)
          .resetPassword(widget.user.id, _password.text);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = apiErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_busy,
        child: AlertDialog(
          scrollable: true,
          title: const Text('Şifre sıfırla'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 280, maxWidth: 420),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.isSelf
                        ? 'Kendi şifrenizi değiştiriyorsunuz. Bütün '
                            'oturumlarınız kapanır; kısa süre içinde yeni '
                            'şifreyle giriş yapmanız gerekir.'
                        : '${widget.user.fullName} için yeni şifre belirleyin. '
                            'Açık oturumları kapanır, hesabı kilitliyse '
                            'açılır.',
                  ),
                  const SizedBox(height: 16),
                  NewPasswordField(controller: _password, enabled: !_busy),
                  if (_error case final error?) ...[
                    const SizedBox(height: 12),
                    Text(error, style: const TextStyle(color: AppColors.error)),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: _busy ? null : () => Navigator.pop(context, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: const Text('Şifreyi değiştir'),
            ),
          ],
        ),
      );
}
