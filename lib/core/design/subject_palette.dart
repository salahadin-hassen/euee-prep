import 'package:flutter/material.dart';

import 'tokens.dart';

/// The color and icon each EUEE subject is recognised by.
///
/// Used on icon tiles, year tiles and per-subject bars, never on text.
class SubjectPalette {
  SubjectPalette._();

  static const Map<String, (Color, IconData)> _subjects = {
    'english': (Color(0xFFB5475E), Icons.menu_book_rounded),
    'mathematics': (Color(0xFF6A4FB3), Icons.functions_rounded),
    'sat': (Color(0xFF0F7F82), Icons.extension_rounded),
    'physics': (Color(0xFFC4661B), Icons.bolt_rounded),
    'chemistry': (Color(0xFF2F6FD0), Icons.science_rounded),
    'biology': (Color(0xFF2F8F5B), Icons.eco_rounded),
    'geography': (Color(0xFF4B8A3B), Icons.public_rounded),
    'history': (Color(0xFF9A6236), Icons.account_balance_rounded),
    'economics': (Color(0xFF8F7420), Icons.bar_chart_rounded),
  };

  static Color accentOf(String slug) =>
      _subjects[slug]?.$1 ?? AppColors.colorSecondary;

  static IconData iconOf(String slug) =>
      _subjects[slug]?.$2 ?? Icons.school_rounded;

  /// Light tint of [accentOf], for the tile behind the icon.
  static Color tintOf(String slug) => accentOf(slug).withValues(alpha: 0.12);
}
