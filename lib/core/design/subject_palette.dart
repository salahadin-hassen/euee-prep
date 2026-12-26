import 'package:flutter/material.dart';

import 'tokens.dart';

/// The color and picture each EUEE subject is recognised by.
///
/// The color is for year tiles and per-subject bars, never for text.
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

  /// Darker than [_subjects], so that white text on them is easy to read.
  static const Map<String, Color> _cards = {
    'english': Color(0xFF9A3A4F),
    'mathematics': Color(0xFF5A42A0),
    'sat': Color(0xFF0C6A6D),
    'physics': Color(0xFFA9500F),
    'chemistry': Color(0xFF2459AE),
    'biology': Color(0xFF22744A),
    'geography': Color(0xFF3E7430),
    'history': Color(0xFF80502B),
    'economics': Color(0xFF75601A),
  };

  /// The question side of the subject's flashcards.
  static Color cardOf(String slug) => _cards[slug] ?? AppColors.colorPrimary;

  static Color accentOf(String slug) =>
      _subjects[slug] ?? AppColors.colorSecondary;

  /// Every subject with a picture.
  static Iterable<String> get pictures =>
      _subjects.keys.map((slug) => pictureOf(slug)!);

  /// The subject's 3D picture, or null for a subject that has none yet.
  static String? pictureOf(String slug) =>
      _subjects.containsKey(slug) ? 'assets/subjects/$slug.webp' : null;
}
