import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/app_button.dart';
import '../../../../core/design/tokens.dart';
import '../../../../core/design/widgets/app_card.dart';
import '../../../../core/utilities/semver.dart';
import '../../../account/presentation/unlock_screen.dart';
import '../../data/note_store.dart';
import '../../data/unit_note_provider.dart';
import '../../domain/models/subject.dart';
import '../../domain/models/unit_note.dart';

/// Offers the unlock above a list whose other units are locked.
class NotesUnlockCard extends StatelessWidget {
  const NotesUnlockCard({super.key, required this.isGuide});

  final bool isGuide;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isGuide ? 'Start with the free part' : 'Start with the free unit',
            style: AppTypography.typeHeading3,
          ),
          const SizedBox(height: AppSpacing.spaceXs),
          Text(
            'The other ${isGuide ? 'parts' : 'units'} come with the full '
            'unlock: one payment for all exam papers, notes, mind maps and '
            'flashcards.',
            style: AppTypography.typeBody,
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          AppButton(
            label: 'Unlock papers and notes',
            onPressed: () => openLifetimeUnlock(context),
          ),
        ],
      ),
    );
  }
}

/// The subject's one download: every grade together. Nothing once the newest
/// notes are on the phone.
class NotesDownloadCard extends ConsumerWidget {
  const NotesDownloadCard({
    super.key,
    required this.subject,
    required this.notes,
    required this.pack,
  });

  final Subject subject;
  final SubjectNotes notes;

  /// Null when offline, or when the server has none for this subject.
  final NotePack? pack;

  /// ", mind maps and flashcards included", as far as the subject has them.
  String get _extras {
    final units = notes.grades.values.expand((units) => units);
    final extras = [
      if (units.any((unit) => unit.asked != null)) 'mind maps',
      if (units.any((unit) => unit.cardCount > 0)) 'flashcards',
    ];
    return extras.isEmpty ? '' : ', ${extras.join(' and ')} included';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final download = ref.watch(noteDownloadProvider);
    final isMine = download.subjectSlug == subject.slug;
    final installed = notes.version;
    final pack = this.pack;
    final isUpdate = installed != null;
    if (isUpdate &&
        (pack == null || compareSemVer(pack.version, installed) <= 0)) {
      return const SizedBox.shrink();
    }
    final size = pack == null ? 0 : (pack.sizeBytes / 1024).ceil();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isUpdate
                ? 'Newer notes are ready'
                : 'Get all ${subject.title} notes',
            style: AppTypography.typeHeading3,
          ),
          const SizedBox(height: AppSpacing.spaceXs),
          Text(
            pack == null
                ? 'Connect to the internet to download them. After that they '
                    'work without it.'
                : 'One download of $size KB$_extras. '
                    'After that they work without internet.',
            style: AppTypography.typeBody,
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          if (isMine && download.isRunning)
            LinearProgressIndicator(
              value: download.progress,
              minHeight: 6,
              color: AppColors.colorSecondary,
              backgroundColor: AppColors.colorBorder,
            )
          else
            AppButton(
              label: pack == null
                  ? 'Try again'
                  : isUpdate
                      ? 'Update notes'
                      : 'Download notes',
              onPressed: () => pack == null
                  ? ref.invalidate(notePacksProvider)
                  : ref.read(noteDownloadProvider.notifier).download(pack),
            ),
          if (isMine && download.error != null) ...[
            const SizedBox(height: AppSpacing.spaceMs),
            Text(
              download.error!,
              style:
                  AppTypography.typeBody.copyWith(color: AppColors.colorError),
            ),
          ],
        ],
      ),
    );
  }
}
