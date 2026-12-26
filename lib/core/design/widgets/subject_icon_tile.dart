import 'package:flutter/material.dart';

import '../subject_palette.dart';
import '../tokens.dart';

/// A subject's picture.
class SubjectIconTile extends StatelessWidget {
  const SubjectIconTile({
    super.key,
    required this.slug,
    this.size = 48,
    this.locked = false,
    this.onNavy = false,
  });

  final String slug;
  final double size;

  /// Grey, for a subject the student can't open yet.
  final bool locked;

  /// On a navy band the picture needs a white tile: parts of it are navy.
  final bool onNavy;

  static const _grey = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 0.55, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final picture = SubjectPalette.pictureOf(slug);
    Widget child = picture == null
        ? Icon(
            Icons.school_rounded,
            size: size * 0.7,
            color: SubjectPalette.accentOf(slug),
          )
        : Image.asset(
            picture,
            excludeFromSemantics: true,
            filterQuality: FilterQuality.medium,
          );
    if (locked) child = ColorFiltered(colorFilter: _grey, child: child);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      padding: onNavy ? const EdgeInsets.all(AppSpacing.spaceXs) : null,
      decoration: onNavy
          ? BoxDecoration(
              color: AppColors.colorSurface,
              borderRadius: BorderRadius.circular(AppRadius.radiusMd),
            )
          : null,
      child: child,
    );
  }
}
