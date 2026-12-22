import 'package:flutter/material.dart';

import '../../../core/config/app_config.dart';
import '../../../core/design/tokens.dart';

/// The privacy policy, readable offline.
///
/// Google Play requires the policy inside the app as well as on the web. Keep
/// the wording in step with `content-studio/app/privacy/page.tsx`.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const _sections = [
    (
      'What stays on your phone',
      'The stream you choose, the papers you download, your answers and '
          'scores, and a random ID made for this installation are saved on '
          'your phone. The app does not send them to us. If backup is turned '
          'on in your Android settings, Google may include them in your own '
          'phone backup.',
    ),
    (
      'What happens when you go online',
      'The app connects to the internet only to show the list of papers and '
          'to download them. Like every website, the companies that host them '
          'for us (Vercel and Supabase) receive your internet address (IP '
          'address) and the time of the request. They may keep this in '
          'technical logs. We do not use it to identify you.',
    ),
    (
      'If you unlock every paper',
      'Free papers need no account. Unlocking every paper needs an email '
          'address, so the unlock can come back on a new phone. We keep that '
          'address, a record of each purchase and whether your account has '
          'the unlock, and use them only to give and restore access. The '
          'payment provider handles the payment; we do not see card or '
          'mobile-money details.',
    ),
    (
      'What we do not do',
      'The app has no advertising and no tracking tools. We do not sell or '
          'share personal information.',
    ),
    (
      'Deleting your information',
      'Uninstall the app, or clear its storage in your Android settings. This '
          'removes your answers and downloaded papers from the phone. To '
          'delete an account, contact us; purchase records may have to be '
          'kept for as long as the law requires.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      appBar: AppBar(
        backgroundColor: AppColors.colorBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text('Privacy', style: AppTypography.typeHeading3),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            for (final (title, body) in _sections) ...[
              Text(title, style: AppTypography.typeHeading3),
              const SizedBox(height: AppSpacing.spaceSm),
              Text(body, style: AppTypography.typeBody),
              const SizedBox(height: AppSpacing.spaceLg),
            ],
            if (AppConfig.apiBaseUrl.isNotEmpty)
              const SelectableText(
                'Full policy: ${AppConfig.apiBaseUrl}/privacy',
                style: AppTypography.typeCaption,
              ),
          ],
        ),
      ),
    );
  }
}
