import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../design/tokens.dart';
import '../providers.dart';
import '../utilities/device.dart';
import '../../features/account/domain/account_repository.dart';
import '../../features/account/presentation/account_screen.dart';
import '../../features/settings/presentation/common_questions_screen.dart';
import '../../features/settings/presentation/privacy_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';

/// The side menu behind the three bars in each tab's header: who is signed
/// in, the app's own pages, then ways to reach us.
class AppMenuDrawer extends ConsumerWidget {
  const AppMenuDrawer({
    super.key,
    this.supportTelegram = AppConfig.supportTelegram,
    this.channelTelegram = AppConfig.channelTelegram,
    this.shareLink = AppConfig.shareLink,
  });

  /// Each row below is left out while it has nowhere to go.
  final String supportTelegram;
  final String channelTelegram;
  final String shareLink;

  void _push(BuildContext context, Widget screen) {
    Navigator.of(context)
      ..pop()
      ..push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  /// Leaves the app through [open], or says that the phone could not.
  Future<void> _leave(
    BuildContext context,
    Future<bool> Function() open,
    String failure,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    if (await open()) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failure)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountSummaryProvider);
    final isSignedOut = account.hasValue && account.value == null;

    final reachUs = [
      if (supportTelegram.isNotEmpty)
        _Item(
          icon: Icons.support_agent_rounded,
          label: 'Contact support',
          onTap: () => _leave(
            context,
            () => openTelegram(supportTelegram),
            'Could not open Telegram. Message @$supportTelegram there.',
          ),
        ),
      if (channelTelegram.isNotEmpty)
        _Item(
          icon: Icons.send_rounded,
          label: 'Join us on Telegram',
          onTap: () => _leave(
            context,
            () => openTelegram(channelTelegram),
            'Could not open Telegram. Search for @$channelTelegram there.',
          ),
        ),
      if (shareLink.isNotEmpty)
        _Item(
          icon: Icons.share_rounded,
          label: 'Share the app',
          onTap: () => _leave(
            context,
            () => shareText('Practise past Grade 12 entrance exam papers with '
                'EUEE Prep: $shareLink'),
            'Could not open the share list.',
          ),
        ),
    ];

    return Drawer(
      backgroundColor: AppColors.colorBackground,
      shape: const RoundedRectangleBorder(),
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          _Header(account: account.valueOrNull, isSignedOut: isSignedOut),
          const SizedBox(height: AppSpacing.spaceSm),
          _Item(
            icon: Icons.person_rounded,
            label: isSignedOut ? 'Sign up or sign in' : 'Account',
            onTap: () => _push(context, const AccountScreen()),
          ),
          _Item(
            icon: Icons.settings_rounded,
            label: 'Settings',
            onTap: () => _push(context, const SettingsScreen()),
          ),
          _Item(
            icon: Icons.help_outline_rounded,
            label: 'Common questions',
            onTap: () => _push(context, const CommonQuestionsScreen()),
          ),
          _Item(
            icon: Icons.shield_rounded,
            label: 'Privacy',
            onTap: () => _push(context, const PrivacyScreen()),
          ),
          if (reachUs.isNotEmpty) ...[
            const Divider(
              height: AppSpacing.spaceMd,
              color: AppColors.colorBorder,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.spaceSm,
                AppSpacing.screen,
                AppSpacing.spaceXs,
              ),
              child: Text(
                'Communicate',
                style: AppTypography.typeBody
                    .copyWith(color: AppColors.colorTextSecondary),
              ),
            ),
            ...reachUs,
          ],
          SizedBox(
            height: MediaQuery.paddingOf(context).bottom + AppSpacing.spaceMd,
          ),
        ],
      ),
    );
  }
}

/// The app's name, then the student's name and number, and the version.
class _Header extends StatelessWidget {
  const _Header({required this.account, required this.isSignedOut});

  final AccountSummary? account;
  final bool isSignedOut;

  @override
  Widget build(BuildContext context) {
    final name = account?.name;
    final phone = _localNumber(account?.phone);
    final small = AppTypography.typeBody.copyWith(color: AppColors.colorTint);

    return ColoredBox(
      color: AppColors.colorPrimary,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.spaceLg,
            AppSpacing.screen,
            AppSpacing.spaceMd,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'EUEE Prep',
                style: AppTypography.typeDisplay.copyWith(color: Colors.white),
              ),
              const SizedBox(height: AppSpacing.spaceLg),
              if (name != null)
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      AppTypography.typeHeading3.copyWith(color: Colors.white),
                ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      phone ?? (isSignedOut ? 'Not signed in' : ''),
                      style: small,
                    ),
                  ),
                  Text('v${AppConfig.currentAppVersion}', style: small),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// '+251911223344' as students write it: '0911 223 344'.
  static String? _localNumber(String? phone) {
    final m = RegExp(r'^\+251(\d{3})(\d{3})(\d{3})$').firstMatch(phone ?? '');
    return m == null ? phone : '0${m[1]} ${m[2]} ${m[3]}';
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
      horizontalTitleGap: AppSpacing.spaceLg,
      leading: Icon(icon, color: AppColors.colorTextSecondary),
      title: Text(
        label,
        style: AppTypography.typeBody.copyWith(fontWeight: FontWeight.w600),
      ),
      onTap: onTap,
    );
  }
}
