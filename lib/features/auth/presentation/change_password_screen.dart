import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/new_password_field.dart';
import '../application/account_providers.dart';

/// Kullanici kendi sifresini degistirir (tum roller).
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _repeat = TextEditingController();
  Map<String, String> _serverErrors = const {};
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _serverErrors = const {};
      _error = null;
    });
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);

    try {
      await ref.read(accountRepositoryProvider).changePassword(
            currentPassword: _current.text,
            newPassword: _next.text,
          );
      TextInput.finishAutofillContext();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
            'Şifreniz değiştirildi. Diğer cihazlardaki oturumlar kapatıldı.'),
      ));
      context.canPop() ? context.pop() : context.go('/');
    } on Object catch (e) {
      if (!mounted) return;
      final fields = apiFieldErrors(e);
      setState(() {
        _busy = false;
        _serverErrors = fields;
        _error = fields.isEmpty ? apiErrorMessage(e) : null;
      });
      _formKey.currentState!.validate();
    }
  }

  void _clearServerErrors() {
    if (_serverErrors.isEmpty) return;
    setState(() => _serverErrors = const {});
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Şifre değiştir')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: EdgeInsets.all(constraints.maxWidth >= Breakpoints.medium
                ? AppSpace.xxl
                : AppSpace.xl),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Form(
                  key: _formKey,
                  child: AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _current,
                          enabled: !_busy,
                          obscureText: true,
                          autofillHints: const [AutofillHints.password],
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Mevcut şifre',
                            errorMaxLines: 3,
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) => v == null || v.isEmpty
                              ? 'Mevcut şifre zorunludur.'
                              : _serverErrors['currentPassword'],
                          onChanged: (_) => _clearServerErrors(),
                        ),
                        const SizedBox(height: AppSpace.lg),
                        NewPasswordField(
                          controller: _next,
                          enabled: !_busy,
                          serverError: _serverErrors['newPassword'],
                          onChanged: _clearServerErrors,
                        ),
                        const SizedBox(height: AppSpace.lg),
                        TextFormField(
                          controller: _repeat,
                          enabled: !_busy,
                          obscureText: true,
                          autofillHints: const [AutofillHints.newPassword],
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _submit(),
                          decoration: const InputDecoration(
                            labelText: 'Yeni şifre (tekrar)',
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) =>
                              v == _next.text ? null : 'Şifreler aynı değil.',
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: AppSpace.lg),
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              _error!,
                              style: textTheme.bodyMedium
                                  ?.copyWith(color: AppColors.error),
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpace.xl),
                        SizedBox(
                          height: 52,
                          child: FilledButton(
                            onPressed: _busy ? null : _submit,
                            child: _busy
                                ? const SizedBox.square(
                                    dimension: 22,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2.5, color: Colors.white),
                                  )
                                : const Text('Şifreyi değiştir'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
