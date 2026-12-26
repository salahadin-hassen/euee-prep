import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/database/app_database.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/app_header.dart';
import '../../../core/design/widgets/app_card.dart';
import '../../../core/design/widgets/section_title.dart';
import '../../../core/design/widgets/status_message.dart';
import '../../../core/providers.dart';
import '../../streams/domain/models/stream_model.dart';
import '../../subjects/presentation/subject_actions.dart';
import 'privacy_screen.dart';

/// Settings, opened from the menu: the student's stream, and facts about
/// the app.
///
/// Changing the Preferred Stream does not change any Entitlement.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      body: Column(
        children: [
          const AppHeader(
            title: 'Settings',
            subtitle: 'Your stream and the app',
            leading: HeaderLeading.back,
          ),
          Expanded(
            child: SafeArea(
              top: false,
              child: AsyncView(
                value: ref.watch(allStreamsProvider),
                onRetry: () => ref.invalidate(allStreamsProvider),
                data: (streams) => ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screen,
                    AppSpacing.spaceSm,
                    AppSpacing.screen,
                    AppSpacing.spaceLg,
                  ),
                  children: [
                    const SectionTitle(title: 'Your stream'),
                    AppListCard(
                      rows: [for (final stream in streams) _StreamRow(stream)],
                    ),
                    const SizedBox(height: AppSpacing.spaceMs),
                    const SectionTitle(title: 'About'),
                    AppListCard(
                      rows: [
                        AppListRow(
                          title: 'Privacy',
                          subtitle: 'What the app saves and sends',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const PrivacyScreen(),
                            ),
                          ),
                        ),
                        AppListRow(
                          title: 'Licences',
                          subtitle: 'Open source software and fonts',
                          onTap: () => showLicensePage(
                            context: context,
                            applicationName: 'EUEE Prep',
                            applicationVersion: AppConfig.currentAppVersion,
                          ),
                        ),
                        const AppListRow(
                          title: 'Version',
                          trailing: Text(
                            AppConfig.currentAppVersion,
                            style: AppTypography.typeBody,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StreamRow extends ConsumerWidget {
  const _StreamRow(this.stream);

  final StreamModel stream;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isCurrent =
        ref.watch(preferredStreamIdProvider).valueOrNull == stream.id;
    // Fails closed: locked while loading or on error.
    final isOpen =
        ref.watch(streamAccessProvider(stream.id)).valueOrNull ?? false;

    return Semantics(
      selected: isCurrent,
      child: AppListRow(
        title: streamDisplayName(stream.slug),
        subtitle: isCurrent
            ? 'Shown on Home and Subjects'
            : isOpen
                ? 'Tap to switch'
                : 'Locked. Tap to unlock',
        trailing: Icon(
          isCurrent
              ? Icons.check_circle_rounded
              : isOpen
                  ? Icons.circle_outlined
                  : Icons.lock_outline,
          color: isCurrent ? AppColors.colorPrimary : AppColors.colorOutline,
        ),
        onTap: isCurrent
            ? null
            : isOpen
                ? () => _switchTo(context, ref)
                : () => openUnlock(context, ref, stream.id),
      ),
    );
  }

  Future<void> _switchTo(BuildContext context, WidgetRef ref) async {
    await ref
        .read(databaseProvider)
        .setSetting('preferred_stream_id', '${stream.id}');
    if (!context.mounted) return;
    ref.invalidate(preferredStreamIdProvider);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Switched to ${streamDisplayName(stream.slug)}'),
        ),
      );
  }
}
