import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/app_card.dart';
import '../../../core/design/widgets/status_message.dart';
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
      appBar: AppBar(
        backgroundColor: AppColors.colorBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text('EUEE Prep', style: AppTypography.typeHeading2),
      ),
      body: SafeArea(
        child: AsyncView(
          value: ref.watch(allStreamsProvider),
          onRetry: () => ref.invalidate(allStreamsProvider),
          data: (streams) => Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.spaceMd,
                    AppSpacing.spaceLg,
                    AppSpacing.spaceMd,
                    AppSpacing.spaceMd,
                  ),
                  children: [
                    const Text(
                      'Choose your stream',
                      style: AppTypography.typeDisplay,
                    ),
                    const SizedBox(height: AppSpacing.spaceMd),
                    const Text(
                      'Select the stream that matches your academic track. '
                      'You can change this later in Settings.',
                      style: AppTypography.typeBody,
                    ),
                    const SizedBox(height: AppSpacing.spaceXl),
                    for (final stream in streams) ...[
                      _StreamOption(
                        stream: stream,
                        isSelected: _selected?.id == stream.id,
                        onTap: () => setState(() => _selected = stream),
                      ),
                      const SizedBox(height: AppSpacing.spaceMd),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.spaceMd),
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

/// One stream: its picture, name and subjects.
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
    // The subjects only this stream has come first: they tell the two apart.
    bool isShared(String slug) => SubjectCatalog.byStream.entries
        .any((s) => s.key != stream.slug && s.value.containsKey(slug));
    final titles = [
      for (final s in subjects.entries)
        if (!isShared(s.key)) s.value,
      for (final s in subjects.entries)
        if (isShared(s.key)) s.value,
    ];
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
            isSelected ? AppColors.colorPrimary : AppColors.colorBorder,
        borderWidth: isSelected ? 2 : AppStroke.strokeThin,
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.colorPrimary
                    : AppColors.colorDisabled.withValues(alpha: 0.3),
                shape: BoxShape.circle,
              ),
              child: Text(
                _pictures[stream.slug] ?? '\u{1F4DA}',
                style: const TextStyle(fontSize: 24),
                textScaler: TextScaler.noScaling,
              ),
            ),
            const SizedBox(width: AppSpacing.spaceMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    streamDisplayName(stream.slug),
                    style: AppTypography.typeHeading3,
                  ),
                  const SizedBox(height: AppSpacing.spaceXs),
                  Text(
                    titles.join(', '),
                    style: AppTypography.typeCaption,
                  ),
                ],
              ),
            ),
            if (isSelected) ...[
              const SizedBox(width: AppSpacing.spaceSm),
              const Icon(Icons.check_circle, color: AppColors.colorPrimary),
            ],
          ],
        ),
      ),
    );
  }
}

/// Microscope and classical building.
const _pictures = {
  'natural_science': '\u{1F52C}',
  'social_science': '\u{1F3DB}\u{FE0F}',
};
