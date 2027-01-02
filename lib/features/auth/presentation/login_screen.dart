import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_version.dart';
import '../../../core/config/env.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../application/auth_controller.dart';
import '../data/fake_auth_repository.dart';
import '../domain/auth_repository.dart';

/// Giris ekrani. Kayit yok: kullanicilari yonetici ekler.
///
/// Telefonda tam genislik; tablet ve web'de ortada en fazla 420 px'lik kart.
/// Basarili giriste yonlendirmeyi router yapar (oturum durumu degisir).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.showDemoUsers = Env.useFakeApi});

  /// Ornek veri modunda demo kullanicilar listelenir. Release'te hicbir
  /// zaman gosterilmez (sabit kosul, derleyici bolumu atar).
  final bool showDemoUsers;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).signIn(
            email: _email.text,
            password: _password.text,
          );
      TextInput.finishAutofillContext();
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on Object {
      if (mounted) setState(() => _error = 'Beklenmeyen bir hata oluştu.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _fillDemo(String email) {
    _email.text = email;
    _password.text = FakeAuthRepository.demoPassword;
    setState(() => _error = null);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= Breakpoints.medium;
            final form = _buildForm(textTheme);
            return Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(wide ? AppSpace.xxl : AppSpace.xl),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: wide
                      ? DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(AppRadius.lg),
                            border: Border.all(color: AppColors.line),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpace.xxl),
                            child: form,
                          ),
                        )
                      : form,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildForm(TextTheme textTheme) {
    return Form(
      key: _formKey,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'TOPTAN KATALOG',
              style: textTheme.labelSmall?.copyWith(color: AppColors.clay),
            ),
            const SizedBox(height: AppSpace.xs),
            Text('Giriş yap', style: textTheme.headlineMedium),
            const SizedBox(height: AppSpace.sm),
            Text(
              'Hesabınız yoksa yöneticinizden isteyin.',
              style: textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted),
            ),
            const SizedBox(height: AppSpace.xl),
            TextFormField(
              controller: _email,
              enabled: !_busy,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [
                AutofillHints.email,
                AutofillHints.username
              ],
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'E-posta',
                prefixIcon: Icon(Icons.mail_outline),
                border: OutlineInputBorder(),
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'E-posta zorunludur.'
                  : null,
            ),
            const SizedBox(height: AppSpace.lg),
            TextFormField(
              controller: _password,
              enabled: !_busy,
              obscureText: _obscure,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              onFieldSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'Şifre',
                prefixIcon: const Icon(Icons.lock_outline),
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'Şifreyi göster' : 'Şifreyi gizle',
                  icon: Icon(_obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Şifre zorunludur.' : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpace.lg),
              Semantics(
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.error_outline,
                        color: AppColors.error, size: 20),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Text(
                        _error!,
                        style: textTheme.bodyMedium
                            ?.copyWith(color: AppColors.error),
                      ),
                    ),
                  ],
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
                    : const Text('Giriş yap'),
              ),
            ),
            if (!kReleaseMode && widget.showDemoUsers) ...[
              const SizedBox(height: AppSpace.xl),
              Text(
                'Örnek veri modu: bir rol seçin (şifre ${FakeAuthRepository.demoPassword})',
                style: textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
              ),
              const SizedBox(height: AppSpace.sm),
              Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.sm,
                children: [
                  for (final u in FakeAuthRepository.demoUsers)
                    ActionChip(
                      label: Text(u.role.label),
                      onPressed: _busy ? null : () => _fillDemo(u.email),
                    ),
                ],
              ),
            ],
            const SizedBox(height: AppSpace.sm),
            TextButton(
              onPressed: _busy ? null : () => context.push('/update'),
              child: const Text('Sürüm $appVersionName · Uygulama güncelle'),
            ),
          ],
        ),
      ),
    );
  }
}
