import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../design/tokens.dart';
import '../providers.dart';
import '../../features/account/presentation/account_screen.dart';
import '../../features/settings/presentation/privacy_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';

/// The side menu behind the three bars in each tab's header: the student's
/// account first, then settings and facts about the app.
class AppMenuDrawer extends ConsumerWidget {
  const AppMenuDrawer({super.key});

  void _push(BuildContext context, Widget screen) {
    Navigator.of(context)
      ..pop()
      ..push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streamId = ref.watch(preferredStreamIdProvider).valueOrNull;
    final streams = ref.watch(allStreamsProvider).valueOrNull ?? const [];
    final stream = streams.where((s) => s.id == streamId).firstOrNull;

    return Drawer(
      backgroundColor: AppColors.colorBackground,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.horizontal(right: Radius.circular(AppRadius.radiusLg)),
      ),
      // Scrolls as one when a small or sideways phone has no room for it all.
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: _AccountHeader(
              onTap: () => _push(context, const AccountScreen()),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceSm),
            sliver: SliverList.list(
              children: [
                _Item(
                  icon: Icons.settings_outlined,
                  label: 'Settings',
                  detail: stream == null
                      ? 'Your stream'
                      : streamDisplayName(stream.slug),
                  onTap: () => _push(context, const SettingsScreen()),
                ),
                _Item(
                  icon: Icons.shield_outlined,
                  label: 'Privacy',
                  detail: 'What the app saves and sends',
                  onTap: () => _push(context, const PrivacyScreen()),
                ),
              ],
            ),
          ),
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: _Footer(),
            ),
          ),
        ],
      ),
    );
  }
}

/// Who is signed in and what they can open; the whole block opens Account.
class _AccountHeader extends ConsumerWidget {
  const _AccountHeader({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(accountSummaryProvider);
    final account = summary.valueOrNull;
    final (title, detail) = switch (account) {
      // Not known yet, or unreadable: the Account screen says more.
      null when !summary.hasValue => ('Account', null),
      null => ('Sign up or sign in', 'To unlock every paper'),
      _ when account.needsSignIn => ('Sign in again', 'Your sign-in expired'),
      _ => (
          _localNumber(account.phone) ?? 'Your account',
          account.hasLifetimeAccess ? 'Every paper unlocked' : 'Free papers',
        ),
    };

    return Material(
      color: AppColors.colorPrimary,
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.spaceLg,
                AppSpacing.spaceMs,
                AppSpacing.spaceLg,
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: const BoxDecoration(
                      color: AppColors.colorPrimaryRaised,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.person_rounded,
                        color: Colors.white, size: 26),
                  ),
                  const SizedBox(width: AppSpacing.spaceMs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: AppTypography.typeHeading3
                              .copyWith(color: Colors.white),
                        ),
                        if (detail != null)
                          Text(
                            detail,
                            style: AppTypography.typeCaption
                                .copyWith(color: AppColors.colorTint),
                          ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded,
                      color: AppColors.colorTint),
                ],
              ),
            ),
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

/// Small print: rarely needed, so it stays out of the way at the bottom.
class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          0,
          AppSpacing.spaceSm,
          AppSpacing.spaceSm,
        ),
        child: Row(
          children: [
            const Expanded(
              child: Text(
                'Version ${AppConfig.currentAppVersion}',
                style: AppTypography.typeCaption,
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                showLicensePage(
                  context: context,
                  applicationName: 'EUEE Prep',
                  applicationVersion: AppConfig.currentAppVersion,
                );
              },
              child: Text(
                'Licences',
                style: AppTypography.typeCaption
                    .copyWith(color: AppColors.colorSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.icon,
    required this.label,
    required this.detail,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
      // As wide as the header's badge, so every label starts on one edge.
      horizontalTitleGap: AppSpacing.spaceMs,
      leading: SizedBox(
        width: 48,
        child: Icon(icon, color: AppColors.colorPrimary),
      ),
      title: Text(label, style: AppTypography.typeHeading3),
      subtitle: Text(detail, style: AppTypography.typeCaption),
      onTap: onTap,
    );
  }
}
