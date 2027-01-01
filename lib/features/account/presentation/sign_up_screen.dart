import 'package:flutter/material.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import 'sign_in_form.dart';

/// The first screen of a new installation. Skipping it costs nothing: free
/// papers need no account.
class SignUpScreen extends StatelessWidget {
  const SignUpScreen({super.key, required this.onDone});

  /// Signed in, or skipped.
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      appBar: AppBar(
        backgroundColor: AppColors.colorBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text('EUEE Prep', style: AppTypography.typeHeading2),
        actions: [
          AppButton(
            key: const Key('sign-up-skip'),
            label: 'Skip',
            variant: AppButtonVariant.text,
            onPressed: onDone,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.spaceMd,
            AppSpacing.spaceLg,
            AppSpacing.spaceMd,
            AppSpacing.spaceMd,
          ),
          children: [
            const Text('Create your account', style: AppTypography.typeDisplay),
            const SizedBox(height: AppSpacing.spaceMd),
            const Text(
              'Free papers work without one. You need an account to unlock '
              'every paper. You sign up once and stay signed in.',
              style: AppTypography.typeBody,
            ),
            const SizedBox(height: AppSpacing.spaceXl),
            SignInForm(onSignedIn: onDone),
          ],
        ),
      ),
    );
  }
}
