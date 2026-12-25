import 'package:flutter/material.dart';

import 'tokens.dart';

/// The color each EUEE subject is recognised by.
///
/// Used on icon tiles, year tiles and per-subject bars, never on text.
class SubjectPalette {
  SubjectPalette._();

  static const Map<String, Color> _subjects = {
    'english': Color(0xFFB5475E),
    'mathematics': Color(0xFF6A4FB3),
    'sat': Color(0xFF0F7F82),
    'physics': Color(0xFFC4661B),
    'chemistry': Color(0xFF2F6FD0),
    'biology': Color(0xFF2F8F5B),
    'geography': Color(0xFF4B8A3B),
    'history': Color(0xFF9A6236),
    'economics': Color(0xFF8F7420),
  };

  static Color accentOf(String slug) =>
      _subjects[slug] ?? AppColors.colorSecondary;

  /// [accentOf] pulled towards the app's navy, for the solid icon tile.
  static Color tileOf(String slug) =>
      Color.lerp(accentOf(slug), AppColors.colorPrimary, 0.16)!;
}
