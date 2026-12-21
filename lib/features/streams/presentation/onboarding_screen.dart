import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/app_card.dart';
import '../../../core/design/widgets/status_message.dart';
import '../../../core/design/widgets/subject_icon_tile.dart';
import '../../../core/navigation/app_shell.dart';
import '../../../core/providers.dart';
import '../../subjects/domain/services/subject_catalog.dart';
import '../domain/models/stream_model.dart';

/// First launch: the student picks a stream, which is kept as the Preferred
/// Stream, and goes on to Home whatever the entitlement status.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  StreamModel? _selected;

  Future<void> _continue() async {
    await ref
        .read(databaseProvider)
        .setSetting('preferred_stream_id', '${_selected!.id}');

    // Read through a cached provider: refresh it so the shell about to open
    // sees the value just written.
    if (!mounted) return;
    ref.invalidate(preferredStreamIdProvider);
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const AppShell()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      body: SafeArea(
        child: AsyncView(
          value: ref.watch(allStreamsProvider),
          onRetry: () => ref.invalidate(allStreamsProvider),
          data: (streams) => Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screen,
                    AppSpacing.spaceXl,
                    AppSpacing.screen,
                    AppSpacing.spaceLg,
                  ),
                  children: [
                    Text(
                      'EUEE Prep',
                      style: AppTypography.typeHeading3
                          .copyWith(color: AppColors.colorSecondary),
                    ),
                    const SizedBox(height: AppSpacing.spaceSm),
                    const Text(
                      'Which stream are you in?',
                      style: AppTypography.typeDisplay,
                    ),
                    const SizedBox(height: AppSpacing.spaceSm),
                    Text(
                      'You will get past entrance exam papers for its '
                      'subjects. You can switch later in Settings.',
                      style: AppTypography.typeBody
                          .copyWith(color: AppColors.colorTextSecondary),
                    ),
                    const SizedBox(height: AppSpacing.spaceLg),
                    for (final stream in streams) ...[
                      _StreamOption(
                        stream: stream,
                        isSelected: _selected?.id == stream.id,
                        onTap: () => setState(() => _selected = stream),
                      ),
                      const SizedBox(height: AppSpacing.spaceMs),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.screen),
                child: AppButton(
                  label: 'Continue',
                  isFullWidth: true,
                  onPressed: _selected == null ? null : _continue,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One stream, shown by the subjects only it has.
class _StreamOption extends StatelessWidget {
  const _StreamOption({
    required this.stream,
    required this.isSelected,
    required this.onTap,
  });

  final StreamModel stream;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subjects = SubjectCatalog.byStream[stream.slug] ?? const {};
    final own = subjects.keys
        .where(
          (slug) => SubjectCatalog.byStream.entries
              .where((s) => s.key != stream.slug)
              .every((s) => !s.value.containsKey(slug)),
        )
        .toList();

    return Semantics(
      label: streamDisplayName(stream.slug),
      button: true,
      selected: isSelected,
      excludeSemantics: true,
      onTap: onTap,
      child: AppCard(
        onTap: onTap,
        color: isSelected ? AppColors.colorTint : AppColors.colorSurface,
        borderColor:
            isSelected ? AppColors.colorSecondary : AppColors.colorBorder,
        borderWidth:
            isSelected ? AppStroke.strokeSelected : AppStroke.strokeThin,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    streamDisplayName(stream.slug),
                    style: AppTypography.typeHeading2,
                  ),
                ),
                Icon(
                  isSelected
                      ? Icons.check_circle_rounded
                      : Icons.circle_outlined,
                  color: isSelected
                      ? AppColors.colorPrimary
                      : AppColors.colorOutline,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            Text(subjects.values.join(', '), style: AppTypography.typeCaption),
            const SizedBox(height: AppSpacing.spaceMd),
            Row(
              children: [
                for (final slug in own) ...[
                  SubjectIconTile(slug: slug, size: 40),
                  const SizedBox(width: AppSpacing.spaceSm),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
