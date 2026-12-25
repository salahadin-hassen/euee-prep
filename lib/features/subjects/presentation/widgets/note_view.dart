import 'package:flutter/material.dart';

import '../../../../core/design/tokens.dart';
import '../../../../core/design/widgets/app_card.dart';
import '../../domain/models/unit_note.dart';

/// The blocks of a [UnitNote], top to bottom.
class NoteView extends StatelessWidget {
  const NoteView({super.key, required this.blocks});

  final List<NoteBlock> blocks;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, block) in blocks.indexed) ...[
          if (i > 0)
            SizedBox(
              height: block is NoteHeading
                  ? AppSpacing.spaceXl
                  : AppSpacing.spaceMs,
            ),
          _block(block),
        ],
      ],
    );
  }

  Widget _block(NoteBlock block) => switch (block) {
        NoteHeading(:final text) => Semantics(
            header: true,
            child: NoteText(text, style: AppTypography.typeHeading2),
          ),
        NoteParagraph(:final text) => NoteText(text),
        NoteFormula(:final lines) => _Formula(lines: lines),
        NoteList(:final items, :final isNumbered) =>
          _List(items: items, isNumbered: isNumbered),
        NoteTable(:final rows) => _Table(rows: rows),
        NoteCard(:final title, :final blocks) => AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                NoteText(
                  title,
                  style: AppTypography.typeHeading3
                      .copyWith(color: AppColors.colorSecondary),
                ),
                const SizedBox(height: AppSpacing.spaceSm),
                NoteView(blocks: blocks),
              ],
            ),
          ),
      };
}

/// Text with the bold, subscripts and superscripts of [parseNoteText].
class NoteText extends StatelessWidget {
  const NoteText(
    this.source, {
    super.key,
    this.style = AppTypography.typeReading,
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
                ),
              )
            else
              for (final run in word) _span(run),
        ],
      ),
      style: style,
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

  static TextStyle? _bold(NoteRun run) =>
      run.isBold ? const TextStyle(fontWeight: FontWeight.w700) : null;
}

class _Formula extends StatelessWidget {
  const _Formula({required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.spaceMs,
        vertical: AppSpacing.spaceMs,
      ),
      decoration: BoxDecoration(
        color: AppColors.colorSurfaceMuted,
        borderRadius: BorderRadius.circular(AppRadius.radiusMd),
      ),
      child: Column(
        children: [
          for (final line in lines) NoteText(line, textAlign: TextAlign.center),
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
    return Column(
      children: [
        for (final (i, item) in items.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpacing.spaceSm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 22),
                child: Text(
                  isNumbered ? '${i + 1}. ' : '•',
                  semanticsLabel: isNumbered ? null : '',
                  style: AppTypography.typeReading,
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
    return Table(
      border: const TableBorder(
        horizontalInside: BorderSide(color: AppColors.colorBorder),
      ),
      children: [
        for (final (i, row) in rows.indexed)
          TableRow(
            children: [
              for (final cell in row)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    0,
                    AppSpacing.spaceSm,
                    AppSpacing.spaceSm,
                    AppSpacing.spaceSm,
                  ),
                  child: NoteText(
                    cell,
                    style: i == 0
                        ? AppTypography.typeCaption
                            .copyWith(fontWeight: FontWeight.w600)
                        : AppTypography.typeReading
                            .copyWith(fontSize: 16, height: 1.35),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
