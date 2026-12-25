import 'package:flutter/material.dart';

import '../subject_art.dart';
import '../subject_palette.dart';
import '../tokens.dart';

/// Tinted square holding a subject's icon.
class SubjectIconTile extends StatelessWidget {
  const SubjectIconTile({
    super.key,
    required this.slug,
    this.size = 44,
    this.locked = false,
  });

  final String slug;
  final double size;

  /// Muted, for a subject the student can't open yet.
  final bool locked;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: locked ? AppColors.colorBorder : SubjectPalette.tileOf(slug),
        borderRadius: BorderRadius.circular(AppRadius.radiusMd),
      ),
      child: CustomPaint(
        size: Size.square(size),
        painter: SubjectArt(
          slug: slug,
          ink: locked ? AppColors.colorTextSecondary : Colors.white,
        ),
      ),
    );
  }
}
