import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../design/tokens.dart';
import '../providers.dart';
import '../../features/account/presentation/account_screen.dart';
import '../../features/settings/presentation/privacy_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';

/// The side menu behind the three bars in each tab's header: settings and
/// facts about the app.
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: AppColors.colorPrimary,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.screen,
                  AppSpacing.screen,
                  AppSpacing.screen,
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.radiusMd),
                      child: Container(
                        width: 48,
                        height: 48,
                        color: Colors.white.withValues(alpha: 0.12),
                        child: const Icon(
                          Icons.school_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.spaceMs),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'EUEE Prep',
                            style: AppTypography.typeHeading2.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (stream != null)
                            Text(
                              streamDisplayName(stream.slug),
                              style: AppTypography.typeCaption.copyWith(
                                color: Colors.white.withValues(alpha: 0.72),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          _Item(
            icon: Icons.settings_outlined,
            label: 'Settings',
            detail: 'Your stream',
            onTap: () => _push(context, const SettingsScreen()),
          ),
          _Item(
            icon: Icons.person_outline_rounded,
            label: 'Account',
            detail: (ref.watch(lifetimeAccessProvider).valueOrNull ?? false)
                ? 'Every paper unlocked'
                : 'Unlock or restore papers',
            onTap: () => _push(context, const AccountScreen()),
          ),
          _Item(
            icon: Icons.shield_outlined,
            label: 'Privacy',
            detail: 'What the app saves and sends',
            onTap: () => _push(context, const PrivacyScreen()),
          ),
          _Item(
            icon: Icons.description_outlined,
            label: 'Licences',
            detail: 'Open source software and fonts',
            onTap: () {
              Navigator.of(context).pop();
              showLicensePage(
                context: context,
                applicationName: 'EUEE Prep',
                applicationVersion: AppConfig.currentAppVersion,
              );
            },
          ),
          const Spacer(),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.screen),
              child: Text(
                'Version ${AppConfig.currentAppVersion}',
                style: AppTypography.typeCaption,
              ),
            ),
          ),
        ],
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
      leading: Icon(icon, color: AppColors.colorPrimary),
      title: Text(label, style: AppTypography.typeHeading3),
      subtitle: Text(detail, style: AppTypography.typeCaption),
      onTap: onTap,
    );
  }
}
