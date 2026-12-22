import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import '../../../core/providers.dart';
import 'account_messages.dart';
import 'sign_in_form.dart';
import 'unlock_screen.dart';

/// Account and restore. Optional: free papers never need it.
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  bool _busy = false;
  String? _note;

  void _bump() {
    ref.read(accountRevisionProvider.notifier).state++;
    ref.read(studyRevisionProvider.notifier).state++;
  }

  Future<void> _sync() async {
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      final has = await ref.read(accountRepositoryProvider).syncEntitlements();
      _note = has
          ? 'Access checked: every paper is unlocked.'
          : 'Access checked: this account has not unlocked the papers.';
    } catch (e) {
      _note = accountErrorText(e);
    }
    _bump();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _signOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'Paid papers lock on this phone until you sign in again. Your '
          'answers and free papers stay.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(accountRepositoryProvider).signOut();
    _bump();
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountSummaryProvider);
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      appBar: AppBar(
        backgroundColor: AppColors.colorBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text('Account', style: AppTypography.typeHeading3),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            ...account.when(
              loading: () => [const LinearProgressIndicator()],
              error: (_, __) => [const Text('Could not read the account.')],
              data: (a) => a == null || a.needsSignIn
                  ? [
                      Text(
                        a == null
                            ? 'You do not need an account for free papers. '
                                'Sign in to unlock every paper, or to restore '
                                'an unlock you bought on another phone.'
                            : 'Your sign-in has expired. Sign in again to '
                                'download paid papers.',
                        style: AppTypography.typeBody,
                      ),
                      const SizedBox(height: AppSpacing.spaceMd),
                      SignInForm(onSignedIn: _sync),
                    ]
                  : [
                      Text(a.email ?? 'Signed in',
                          style: AppTypography.typeHeading3),
                      const SizedBox(height: AppSpacing.spaceXs),
                      Text(
                        a.hasLifetimeAccess
                            ? 'Every paper is unlocked.'
                            : 'Free papers only.',
                        style: AppTypography.typeBody,
                      ),
                      const SizedBox(height: AppSpacing.spaceLg),
                      if (!a.hasLifetimeAccess) ...[
                        AppButton(
                          label: 'Unlock every paper',
                          onPressed: () => openLifetimeUnlock(context),
                          isFullWidth: true,
                        ),
                        const SizedBox(height: AppSpacing.spaceSm),
                      ],
                      AppButton(
                        label: _busy ? 'Checking…' : 'Check access again',
                        variant: AppButtonVariant.secondary,
                        onPressed: _busy ? null : _sync,
                        isFullWidth: true,
                      ),
                      const SizedBox(height: AppSpacing.spaceSm),
                      AppButton(
                        label: 'Sign out',
                        variant: AppButtonVariant.text,
                        onPressed: _signOut,
                      ),
                    ],
            ),
            if (_note != null) ...[
              const SizedBox(height: AppSpacing.spaceMd),
              Text(_note!, style: AppTypography.typeBody),
            ],
          ],
        ),
      ),
    );
  }
}
