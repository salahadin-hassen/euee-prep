import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/app_text_field.dart';
import '../../../core/design/tokens.dart';
import '../../../core/providers.dart';
import '../domain/phone.dart';
import 'account_messages.dart';

/// Email-code sign-in, also the way to restore a purchase on a new phone.
/// No password: the server emails a one-time code. A phone number is required
/// for the record (so the founder can reach a buyer); no SMS is sent to it.
class SignInForm extends ConsumerStatefulWidget {
  const SignInForm({super.key, this.onSignedIn});

  final VoidCallback? onSignedIn;

  @override
  ConsumerState<SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends ConsumerState<SignInForm> {
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _code = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = accountErrorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static const String phoneError =
      'Enter your phone number, for example 0911 223344.';

  Future<void> _sendCode() => _run(() async {
        final phone = normalisePhone(_phone.text);
        if (phone == null) {
          setState(() => _error = phoneError);
          return;
        }
        final email = _email.text.trim();
        if (!email.contains('@')) {
          setState(() => _error = 'Enter your email address.');
          return;
        }
        await ref.read(accountRepositoryProvider).requestCode(email, phone);
        if (mounted) setState(() => _codeSent = true);
      });

  Future<void> _verify() => _run(() async {
        final phone = normalisePhone(_phone.text);
        if (phone == null) {
          setState(() => _error = phoneError);
          return;
        }
        await ref
            .read(accountRepositoryProvider)
            .signIn(_email.text, phone, _code.text);
        ref.read(accountRevisionProvider.notifier).state++;
        ref.read(studyRevisionProvider.notifier).state++;
        widget.onSignedIn?.call();
      });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          key: const Key('account-phone'),
          controller: _phone,
          label: 'Phone number',
          hintText: '0911 223344',
          keyboardType: TextInputType.phone,
          enabled: !_codeSent,
        ),
        const SizedBox(height: AppSpacing.spaceMs),
        AppTextField(
          key: const Key('account-email'),
          controller: _email,
          label: 'Email',
          hintText: 'you@example.com',
        ),
        const SizedBox(height: AppSpacing.spaceMs),
        if (_codeSent) ...[
          Text(
            'If this email can be used, a code is on its way. It can take a '
            'minute; check spam too.',
            style: AppTypography.typeCaption
                .copyWith(color: AppColors.colorTextSecondary),
          ),
          const SizedBox(height: AppSpacing.spaceMs),
          AppTextField(
            key: const Key('account-code'),
            controller: _code,
            label: 'Code from the email',
          ),
          const SizedBox(height: AppSpacing.spaceMs),
          AppButton(
            label: _busy ? 'Signing in…' : 'Sign in',
            onPressed: _busy ? null : _verify,
            isFullWidth: true,
          ),
          AppButton(
            label: 'Send a new code',
            variant: AppButtonVariant.text,
            onPressed: _busy ? null : _sendCode,
          ),
        ] else
          AppButton(
            label: _busy ? 'Sending…' : 'Email me a code',
            onPressed: _busy ? null : _sendCode,
            isFullWidth: true,
          ),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          Text(
            _error!,
            style: AppTypography.typeBody.copyWith(color: AppColors.colorError),
          ),
        ],
      ],
    );
  }
}
