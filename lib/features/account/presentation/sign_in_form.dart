import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/design/app_button.dart';
import '../../../core/design/app_text_field.dart';
import '../../../core/design/tokens.dart';
import '../../../core/providers.dart';
import '../../../core/utilities/device.dart';
import '../data/account_api.dart';
import '../domain/phone.dart';
import 'account_messages.dart';

/// Sign up with a name, phone number and password, or sign in with the last
/// two (Decision 064). Nothing is sent to the number.
class SignInForm extends ConsumerStatefulWidget {
  const SignInForm({super.key, this.onSignedIn, this.isNew = true});

  final VoidCallback? onSignedIn;

  /// Whether the form opens on signing up. The student can switch.
  final bool isNew;

  @override
  ConsumerState<SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends ConsumerState<SignInForm> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  late bool _isNew = widget.isNew;
  bool _busy = false;
  String? _error;
  bool _needsSupport = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  void _switch() => setState(() {
        _isNew = !_isNew;
        _error = null;
        _needsSupport = false;
      });

  Future<void> _submit() async {
    if (_busy) return;
    final name = _name.text.trim();
    final phone = normalisePhone(_phone.text);
    final password = _password.text;
    final problem = _isNew && name.length < 2
        ? 'Enter your name.'
        : phone == null
            ? 'Enter your phone number, for example 0911 223344.'
            : _isNew && password.length < 6
                ? 'Choose a password of at least 6 characters.'
                : password.isEmpty
                    ? 'Enter your password.'
                    : null;
    setState(() {
      _error = problem;
      _needsSupport = false;
      _busy = problem == null;
    });
    if (problem != null) return;
    final account = ref.read(accountRepositoryProvider);
    try {
      if (_isNew) {
        await account.signUp(name: name, phone: phone!, password: password);
      } else {
        await account.signIn(phone: phone!, password: password);
      }
      TextInput.finishAutofillContext();
      if (mounted) widget.onSignedIn?.call();
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = accountErrorText(e);
          _needsSupport = e is AccountApiException &&
              (e.kind == AccountErrorKind.otherPhone ||
                  e.kind == AccountErrorKind.numberTaken);
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: AppSpacing.spaceMs);
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_isNew) ...[
            AppTextField(
              key: const Key('account-name'),
              controller: _name,
              label: 'Name',
              icon: Icons.person_outline,
              autofillHints: const [AutofillHints.name],
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
              enabled: !_busy,
            ),
            gap,
          ],
          AppTextField(
            key: const Key('account-phone'),
            controller: _phone,
            label: 'Phone',
            icon: Icons.phone_outlined,
            prefix: '+251',
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            textInputAction: TextInputAction.next,
            enabled: !_busy,
          ),
          gap,
          AppTextField(
            key: const Key('account-password'),
            controller: _password,
            label: 'Password',
            icon: Icons.lock_outline,
            isPassword: true,
            autofillHints: [
              _isNew ? AutofillHints.newPassword : AutofillHints.password,
            ],
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            enabled: !_busy,
          ),
          if (_error != null) ...[
            gap,
            Text(
              _error!,
              key: const Key('account-error'),
              style:
                  AppTypography.typeBody.copyWith(color: AppColors.colorError),
            ),
          ],
          const SizedBox(height: AppSpacing.spaceMd),
          AppButton(
            key: const Key('account-submit'),
            label: switch ((_isNew, _busy)) {
              (true, false) => 'Sign Up',
              (true, true) => 'Signing up…',
              (false, false) => 'Sign In',
              (false, true) => 'Signing in…',
            },
            onPressed: _busy ? null : _submit,
            isFullWidth: true,
          ),
          AppButton(
            key: const Key('account-switch'),
            label: _isNew
                ? 'Already have an account? Sign in'
                : 'No account yet? Sign up',
            variant: AppButtonVariant.text,
            onPressed: _busy ? null : _switch,
          ),
          if ((!_isNew || _needsSupport) &&
              AppConfig.supportTelegram.isNotEmpty)
            AppButton(
              label: _needsSupport
                  ? 'Message support on Telegram'
                  : 'Forgot your password? Message support',
              variant: AppButtonVariant.text,
              onPressed: () => openTelegram(AppConfig.supportTelegram),
            ),
        ],
      ),
    );
  }
}
