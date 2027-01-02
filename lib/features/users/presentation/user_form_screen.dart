import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/formatting/istanbul_time.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/status_view.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/domain/user_role.dart';
import '../../customers/presentation/widgets/customer_picker_dialog.dart';
import '../application/user_providers.dart';
import '../domain/managed_user.dart';
import '../../../core/widgets/new_password_field.dart';
import 'reset_password_dialog.dart';

const _listPath = '/admin/users';

/// Kullanici ekleme ([userId] null) veya duzenleme. Yalnizca admin.
class UserFormScreen extends ConsumerWidget {
  const UserFormScreen({super.key, this.userId});

  final int? userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = userId;
    if (id == null) return const _UserForm(existing: null);

    final provider = managedUserProvider(id);
    return ref.watch(provider).when(
          data: (user) => _UserForm(
            // Yenilenince (409 sonrasi) form yeni surumle bastan kurulur.
            key: ValueKey((user.id, user.rowVersion)),
            existing: user,
          ),
          loading: () => Scaffold(
            appBar: AppBar(title: const Text('Kullanıcı')),
            body: const Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => Scaffold(
            appBar: AppBar(title: const Text('Kullanıcı')),
            body: StatusView(
              icon: Icons.error_outline_rounded,
              title: 'Kullanıcı açılamadı',
              message: apiErrorMessage(error),
              actionLabel: 'Tekrar dene',
              onAction: () => ref.invalidate(provider),
            ),
          ),
        );
  }
}

class _UserForm extends ConsumerStatefulWidget {
  const _UserForm({super.key, required this.existing});

  final ManagedUser? existing;

  @override
  ConsumerState<_UserForm> createState() => _UserFormState();
}

class _UserFormState extends ConsumerState<_UserForm> {
  final _formKey = GlobalKey<FormState>();

  /// Duzenlenen kayit; sifre sifirlaninca yeni surumuyle degisir.
  late ManagedUser? _existing = widget.existing;

  late final _email = TextEditingController(text: _existing?.email);
  late final _fullName = TextEditingController(text: _existing?.fullName);
  final _password = TextEditingController();
  late UserRole? _role = _existing?.role;
  late UserCustomer? _customer = _existing?.customer;
  late bool _isActive = _existing?.isActive ?? true;
  late bool _canChangeOrderStatus = _existing?.canChangeOrderStatus ?? false;

  Map<String, String> _serverErrors = const {};
  bool _busy = false;

  bool get _isNew => _existing == null;

  @override
  void dispose() {
    _email.dispose();
    _fullName.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _serverErrors = const {});
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final role = _role!; // dogrulama gecti
    final draft = UserDraft(
      fullName: _fullName.text.trim(),
      role: role,
      // Rol bayiden degistirildiyse musteri baglantisi kalkar.
      customer: role.isDealer ? _customer : null,
      isActive: _isActive,
      canChangeOrderStatus:
          role.canHoldOrderPermission && _canChangeOrderStatus,
    );
    final existing = _existing;
    final actions = ref.read(userActionsProvider);

    setState(() => _busy = true);
    try {
      existing == null
          ? await actions.create(draft,
              email: _email.text, password: _password.text)
          : await actions.update(existing, draft);
      if (!mounted) return;
      _notify(existing == null ? 'Kullanıcı eklendi.' : 'Kaydedildi.');
      context.go(_listPath);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (existing != null && isConflict(error)) {
        await _showConflict(apiErrorMessage(error));
        return;
      }
      // Eklemede tek cakisma kayitli e-postadir.
      final fields = isConflict(error)
          ? {'email': apiErrorMessage(error)}
          : apiFieldErrors(error);
      setState(() => _serverErrors = fields);
      _formKey.currentState?.validate();
      if (!fields.keys.any(_fieldNames.contains)) {
        _notify(apiErrorMessage(error));
      }
    }
  }

  static const _fieldNames = {
    'email',
    'password',
    'fullName',
    'role',
    'customerId',
  };

  void _notify(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));

  /// Kullanicinin degisiklikleri kaybolacagi icin acikca sorulur.
  Future<void> _showConflict(String message) async {
    final reload = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kayıt değişmiş'),
        content: Text('$message\n\nGüncel bilgileri yüklerseniz bu formdaki '
            'değişiklikleriniz kaybolur.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Güncel hali yükle'),
          ),
        ],
      ),
    );
    if (reload == true && mounted) {
      ref.invalidate(managedUserProvider(_existing!.id));
    }
  }

  /// Sifirlama kaydin surumunu degistirir. Formdaki kaydedilmemis
  /// degisiklikler korunarak yeni surum alinir; arada baskasi alanlari da
  /// degistirdiyse eski surum kalir ve kaydederken 409 uyarisi cikar.
  Future<void> _resetPassword(bool isSelf) async {
    final before = _existing!;
    final done =
        await showResetPasswordDialog(context, user: before, isSelf: isSelf);
    if (!done || !mounted) return;
    _notify('Şifre değiştirildi.');
    setState(() => _busy = true);
    try {
      final fresh = await ref.read(userRepositoryProvider).getUser(before.id);
      if (!mounted) return;
      if (fresh.toDraft().sameFieldsAs(before.toDraft())) {
        setState(() => _existing = fresh);
      }
    } catch (_) {
      // Sifre degisti; surum alinamadiysa kaydetmede 409 uyarisi cikar.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _clearServerErrors() {
    if (_serverErrors.isNotEmpty) setState(() => _serverErrors = const {});
  }

  @override
  Widget build(BuildContext context) {
    final existing = _existing;
    // Admin kendini pasif yapamaz, rolunu degistiremez (sunucu da reddeder).
    final isSelf = existing != null &&
        existing.id == ref.watch(currentUserProvider.select((u) => u?.id));
    return Scaffold(
      appBar: AppBar(title: Text(existing?.fullName ?? 'Yeni kullanıcı')),
      body: LayoutBuilder(
        builder: (context, constraints) {
          // Genis ekranda alanlar iki sutun.
          final twoColumns = constraints.maxWidth >= 720;
          Widget field(Widget child, {bool full = false}) => SizedBox(
                width: twoColumns && !full
                    ? (constraints.maxWidth.clamp(0, 840) - 48 - 16) / 2
                    : double.infinity,
                child: child,
              );

          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 840),
              child: Form(
                key: _formKey,
                // Tum alanlar hep agacta kalir ki dogrulama hepsini gorsun.
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      field(_text(
                        controller: _fullName,
                        name: 'fullName',
                        label: 'Ad soyad',
                        validator: UserRules.fullName,
                      )),
                      field(_text(
                        controller: _email,
                        name: 'email',
                        label: 'E-posta',
                        helper: 'Girişte kullanılır, sonradan değiştirilemez.',
                        readOnly: !_isNew,
                        keyboardType: TextInputType.emailAddress,
                        validator: _isNew ? UserRules.email : null,
                      )),
                      field(_roleField(isSelf)),
                      if (_role?.isDealer ?? false) field(_customerField()),
                      if (_role?.canHoldOrderPermission ?? false)
                        field(_orderPermissionField(), full: true),
                      if (_isNew)
                        field(NewPasswordField(
                          controller: _password,
                          enabled: !_busy,
                          serverError: _serverErrors['password'],
                          onChanged: _clearServerErrors,
                        )),
                      if (existing != null) ...[
                        field(
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Aktif'),
                            subtitle: Text(isSelf
                                ? 'Kendi hesabınızı pasif yapamazsınız.'
                                : 'Pasif kullanıcı giriş yapamaz; açık '
                                    'oturumları kapanır.'),
                            value: _isActive,
                            onChanged: _busy || isSelf
                                ? null
                                : (v) => setState(() => _isActive = v),
                          ),
                          full: true,
                        ),
                        field(
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.lock_reset),
                            title: const Text('Şifre sıfırla'),
                            subtitle: Text(existing.isLockedOut
                                ? 'Hesap çok sayıda hatalı giriş yüzünden '
                                    'kilitli; yeni şifre kilidi de açar.'
                                : 'Yeni şifre verir, açık oturumları '
                                    'kapatır.'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: _busy ? null : () => _resetPassword(isSelf),
                          ),
                          full: true,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
      // Kaydet hep gorunur: telefonda en alta kaydirmak gerekmez.
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            // heightFactor: cubuk yalnizca dugme kadar yer kaplar.
            child: Align(
              alignment: Alignment.centerRight,
              heightFactor: 1,
              child: FilledButton.icon(
                onPressed: _busy ? null : _save,
                icon: _busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check),
                label: Text(_isNew ? 'Kullanıcıyı ekle' : 'Kaydet'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _roleField(bool isSelf) => DropdownButtonFormField<UserRole>(
        initialValue: _role,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: 'Rol',
          helperText: isSelf ? 'Kendi rolünüzü değiştiremezsiniz.' : null,
          helperMaxLines: 2,
          errorMaxLines: 3,
          border: const OutlineInputBorder(),
        ),
        items: [
          for (final r in UserRole.values)
            DropdownMenuItem(
              value: r,
              child: Text(r.label, overflow: TextOverflow.ellipsis),
            ),
        ],
        validator: (v) =>
            v == null ? 'Rol seçilmelidir.' : _serverErrors['role'],
        onChanged: _busy || isSelf
            ? null
            : (v) {
                _clearServerErrors();
                setState(() {
                  _role = v;
                  // Rol degisince eski izin duser (sunucudaki kural);
                  // yonetici isterse yeniden acar.
                  _canChangeOrderStatus = v == _existing?.role &&
                      (_existing?.canChangeOrderStatus ?? false);
                });
              },
      );

  Widget _orderPermissionField() {
    final existing = _existing;
    final granted = existing != null && existing.role == _role
        ? existing.orderPermission
        : null;
    final scope = _role == UserRole.salesRep
        ? 'Yalnızca kendi müşterilerinin siparişlerini ilerletir ve iptal eder.'
        : 'Bütün siparişleri ilerletir ve iptal eder.';
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('Sipariş durumunu değiştirebilir'),
      subtitle: Text([
        scope,
        if (_canChangeOrderStatus && granted != null)
          'İzni veren: ${granted.grantedByName} · '
              '${formatIstanbulDateTime(granted.grantedAt)}'
        else if (!_canChangeOrderStatus)
          'İzin yokken yalnızca kendi girdiği siparişi onaydan önce iptal '
              'edebilir.',
      ].join('\n')),
      value: _canChangeOrderStatus,
      onChanged:
          _busy ? null : (v) => setState(() => _canChangeOrderStatus = v),
    );
  }

  Widget _customerField() => FormField<UserCustomer>(
        initialValue: _customer,
        validator: (v) => v == null
            ? UserRules.customerRequiredMessage
            : _serverErrors['customerId'],
        builder: (field) => InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: _busy
              ? null
              : () async {
                  final picked = await showCustomerPicker(context);
                  if (picked == null || !mounted) return;
                  _clearServerErrors();
                  final customer =
                      UserCustomer(id: picked.id, name: picked.name);
                  setState(() => _customer = customer);
                  field.didChange(customer);
                },
          child: InputDecorator(
            isEmpty: field.value == null,
            decoration: InputDecoration(
              labelText: 'Müşteri',
              hintText: 'Müşteri seçin',
              helperText: 'Bayi yalnızca bu müşterinin fiyatlarını ve '
                  'siparişlerini görür.',
              helperMaxLines: 3,
              errorText: field.errorText,
              errorMaxLines: 3,
              border: const OutlineInputBorder(),
              suffixIcon: const Icon(Icons.search),
            ),
            child: field.value == null ? null : Text(field.value!.name),
          ),
        ),
      );

  Widget _text({
    required TextEditingController controller,
    required String name,
    required String label,
    String? Function(String?)? validator,
    bool readOnly = false,
    String? helper,
    TextInputType? keyboardType,
  }) =>
      TextFormField(
        controller: controller,
        enabled: !readOnly && !_busy,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          helperText: helper,
          helperMaxLines: 2,
          errorMaxLines: 3,
          border: const OutlineInputBorder(),
        ),
        validator: (v) => validator?.call(v) ?? _serverErrors[name],
        onChanged: (_) => _clearServerErrors(),
      );
}
