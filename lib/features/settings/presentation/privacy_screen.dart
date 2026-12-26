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
      'When something breaks',
      'If the app runs into an error, it tells us the kind of error, where in '
          'the app\'s code it happened and the app version, so we can fix it. '
          'It sends no question, answer, name or phone model.',
    ),
    (
      'If you unlock every paper',
      'Free papers need no account. Unlocking every paper needs an email '
          'address and a phone number, so the unlock can come back on a new '
          'phone and we can reach you about a payment. We send no SMS. When '
          'you report a Telebirr or CBE transfer we keep its method, '
          'transaction reference, amount, time and, if you give it, the '
          'sender\'s name, so we can match it to our account statement. We '
          'never ask for your PIN, password or a code sent to your phone, and '
          'never store them.',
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
