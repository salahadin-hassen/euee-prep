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
      'The stream you choose, the papers and notes you download, and your '
          'answers and scores are saved on your phone. The app does not send '
          'them to us. If backup is turned on in your Android settings, '
          'Google may include them in your own phone backup.',
    ),
    (
      'What happens when you go online',
      'The app connects to the internet to show the list of papers and '
          'notes, to download them, to report an error, and, if you choose '
          'to, to sign in and to unlock every paper. Like every website, the '
          'companies that host them for us (Vercel and Supabase) receive your '
          'internet address (IP address) and the time of the request, and may '
          'keep this in technical logs.\n\n'
          'With a download the app also sends a random ID made for this '
          'installation. To stop misuse we may keep which paper or notes were '
          'downloaded and when, with a scrambled form of that ID and of the '
          'internet address. We do not use any of this to identify you.',
    ),
    (
      'When something breaks',
      'If the app runs into an error, it tells us the kind of error, where in '
          'the app\'s code it happened and the app version, so we can fix it. '
          'It sends no question, answer, name or phone model.',
    ),
    (
      'If you make an account',
      'Free papers need no account. Unlocking every paper does. We keep your '
          'name, phone number and a scrambled form of your password that we '
          'cannot read. We send nothing to the number. An unlocked account '
          'works on one phone, so when you are signed in the app also sends '
          'the ID Android gives it on this phone, and we keep a scrambled '
          'form of it. A new installation sends it once too, to find the '
          'account you already have on this phone and sign you in. If there '
          'is none, we do not keep it with any name or number. Signing out '
          'stops this until you sign in again.\n\n'
          'When you report a Telebirr or CBE transfer we keep its method, '
          'transaction reference, amount, time and, if you give it, the '
          'sender\'s name, so we can match it to our account statement. We '
          'never ask for your Telebirr or bank PIN, password or codes, and '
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
