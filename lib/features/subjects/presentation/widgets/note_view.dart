import 'package:flutter/material.dart';

import '../../../../core/design/tokens.dart';
import '../../../../core/design/widgets/app_card.dart';
import '../../domain/models/unit_note.dart';

/// One numbered part of a note.
class NoteSectionView extends StatelessWidget {
  const NoteSectionView({
    super.key,
    required this.number,
    required this.section,
  });

  final int number;
  final NoteSection section;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: NoteText(
            '$number. ${section.title}',
            style: AppTypography.typeHeading1.copyWith(fontSize: 22),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceMd),
        NoteView(blocks: section.blocks),
      ],
    );
  }
}

/// Blocks of a note, top to bottom.
class NoteView extends StatelessWidget {
  const NoteView({super.key, required this.blocks});

  final List<NoteBlock> blocks;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, block) in blocks.indexed) ...[
          if (i > 0) SizedBox(height: _gap(blocks[i - 1], block)),
          _block(block),
        ],
      ],
    );
  }

  /// Text and its list sit close; boxes get room around them.
  static double _gap(NoteBlock above, NoteBlock below) {
    bool isText(NoteBlock b) => b is NoteParagraph || b is NoteList;
    if (!isText(above) || !isText(below)) return AppSpacing.screen;
    return below is NoteList ? AppSpacing.spaceMs : AppSpacing.spaceMd;
  }

  Widget _block(NoteBlock block) => switch (block) {
        NoteParagraph(:final text) => NoteText(text),
        NoteExam(:final text) => _Exam(text: text),
        NoteFormula(:final label, :final lines) =>
          _Formula(label: label, lines: lines),
        NoteList(:final items, :final isNumbered) =>
          _List(items: items, isNumbered: isNumbered),
        NotePoints(:final points) => AppListCard(
            rows: [
              for (final point in points)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.spaceMd),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      NoteText(
                        point.title,
                        style: AppTypography.typeHeading3,
                      ),
                      const SizedBox(height: AppSpacing.spaceXs),
                      NoteText(point.detail),
                    ],
                  ),
                ),
            ],
          ),
        NoteTable(:final rows) => _Table(rows: rows),
        NoteExample() => _Example(example: block),
      };
}

/// Text with the bold, subscripts and superscripts of [parseNoteText].
class NoteText extends StatelessWidget {
  const NoteText(
    this.source, {
    super.key,
    this.style = AppTypography.typeNote,
    this.textAlign,
  });

  final String source;
  final TextStyle style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final runs = parseNoteText(source);
    return Text.rich(
      TextSpan(
        children: [
          for (final word in _words(runs))
            if (word.any((run) => run.script != NoteScript.none))
              // One piece, so that a line never breaks inside H₃O⁺.
              _inline(
                Text.rich(
                  TextSpan(children: [for (final run in word) _span(run)]),
                  textScaler: TextScaler.noScaling,
                  style: style,
                  strutStyle: _strut,
                ),
              )
            else
              for (final run in word) _span(run),
        ],
      ),
      style: style,
      // Lines with a formula stay as far apart as the others.
      strutStyle: _strut,
      textAlign: textAlign,
      semanticsLabel: runs.map((run) => run.text).join(),
    );
  }

  /// The runs regrouped into words, with the spaces between them.
  static List<List<NoteRun>> _words(List<NoteRun> runs) {
    final words = <List<NoteRun>>[[]];
    for (final run in runs) {
      for (final part in _spaceOrWord.allMatches(run.text)) {
        final piece = (text: part[0]!, isBold: run.isBold, script: run.script);
        if (piece.text.startsWith(' ')) {
          words
            ..add([piece])
            ..add([]);
        } else {
          words.last.add(piece);
        }
      }
    }
    return words;
  }

  static final _spaceOrWord = RegExp(' +|[^ ]+');

  InlineSpan _span(NoteRun run) {
    if (run.script == NoteScript.none) {
      return TextSpan(text: run.text, style: _bold(run));
    }
    final size = style.fontSize!;
    return _inline(
      Transform.translate(
        offset: Offset(
          0,
          size * (run.script == NoteScript.sub ? 0.18 : -0.36),
        ),
        child: Text(
          run.text,
          textScaler: TextScaler.noScaling,
          style: style
              .merge(_bold(run))
              .copyWith(fontSize: size * 0.72, height: 1),
        ),
      ),
    );
  }

  /// The outermost text scales what is inside it, so [child] must not.
  static WidgetSpan _inline(Widget child) => WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: child,
      );

  StrutStyle get _strut =>
      StrutStyle.fromTextStyle(style, forceStrutHeight: true);

  static TextStyle? _bold(NoteRun run) =>
      run.isBold ? const TextStyle(fontWeight: FontWeight.w700) : null;
}

class _Exam extends StatelessWidget {
  const _Exam({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.spaceMd),
      decoration: BoxDecoration(
        color: AppColors.colorAccentTint,
        borderRadius: BorderRadius.circular(AppRadius.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'What the exam asks',
            style: AppTypography.typeHeading3
                .copyWith(color: AppColors.colorWarning),
          ),
          const SizedBox(height: AppSpacing.spaceXs),
          NoteText(text),
        ],
      ),
    );
  }
}

class _Formula extends StatelessWidget {
  const _Formula({required this.label, required this.lines});

  final String label;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.spaceMd),
      decoration: BoxDecoration(
        color: AppColors.colorSurfaceMuted,
        borderRadius: BorderRadius.circular(AppRadius.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: _label),
          const SizedBox(height: AppSpacing.spaceXs),
          for (final line in lines)
            NoteText(
              line,
              style: AppTypography.typeNote.copyWith(
                fontSize: 18,
                height: 1.75,
                fontWeight: FontWeight.w500,
                color: AppColors.colorPrimary,
              ),
            ),
        ],
      ),
    );
  }
}

final _label = AppTypography.typeCaption
    .copyWith(fontSize: 14, fontWeight: FontWeight.w600);

class _Example extends StatelessWidget {
  const _Example({required this.example});

  final NoteExample example;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.spaceMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                NoteText(
                  'Example: ${example.title}',
                  style: AppTypography.typeHeading3
                      .copyWith(color: AppColors.colorSecondary),
                ),
                const SizedBox(height: AppSpacing.spaceSm),
                NoteView(blocks: example.blocks),
              ],
            ),
          ),
          Container(
            color: AppColors.colorSurfaceMuted,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.spaceMd,
              vertical: AppSpacing.spaceMs,
            ),
            child: NoteText(
              'Answer: **${example.answer}**',
              style: AppTypography.typeNote
                  .copyWith(color: AppColors.colorPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

class _List extends StatelessWidget {
  const _List({required this.items, required this.isNumbered});

  final List<String> items;
  final bool isNumbered;

  @override
  Widget build(BuildContext context) {
    final markStyle = AppTypography.typeNote.copyWith(
      color: AppColors.colorSecondary,
      fontWeight: FontWeight.w700,
    );
    return Column(
      children: [
        for (final (i, item) in items.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpacing.spaceSm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 24),
                child: Text(
                  isNumbered ? '${i + 1}. ' : '•',
                  semanticsLabel: isNumbered ? null : '',
                  style: markStyle,
                  strutStyle: StrutStyle.fromTextStyle(
                    markStyle,
                    forceStrutHeight: true,
                  ),
                ),
              ),
              Expanded(child: NoteText(item)),
            ],
          ),
        ],
      ],
    );
  }
}

class _Table extends StatelessWidget {
  const _Table({required this.rows});

  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) {
    final cell = AppTypography.typeNote.copyWith(fontSize: 15, height: 1.45);
    return AppCard(
      padding: EdgeInsets.zero,
      child: Table(
        border: const TableBorder(
          horizontalInside: BorderSide(color: AppColors.colorBorder),
        ),
        children: [
          for (final (i, row) in rows.indexed)
            TableRow(
              decoration: i == 0
                  ? const BoxDecoration(color: AppColors.colorSurfaceMuted)
                  : null,
              children: [
                for (final (j, text) in row.indexed)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.spaceMs,
                      AppSpacing.spaceMs,
                      AppSpacing.spaceXs,
                      AppSpacing.spaceMs,
                    ),
                    child: NoteText(
                      text,
                      style: i == 0
                          ? _label
                          : j == 0
                              ? cell.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.colorPrimary,
                                )
                              : cell,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
