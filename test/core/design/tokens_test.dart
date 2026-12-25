import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/design/tokens.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

void main() {
  test('text is readable on the page, cards and tints', () {
    const texts = {
      'primary': AppColors.colorTextPrimary,
      'secondary': AppColors.colorTextSecondary,
      'link': AppColors.colorSecondary,
      'warning': AppColors.colorWarning,
      'error': AppColors.colorError,
      'success': AppColors.colorSuccess,
    };
    const surfaces = {
      'page': AppColors.colorBackground,
      'card': AppColors.colorSurface,
      'muted': AppColors.colorSurfaceMuted,
    };
    for (final text in texts.entries) {
      for (final surface in surfaces.entries) {
        expect(contrast(text.value, surface.value), greaterThanOrEqualTo(4.5),
            reason: '${text.key} on ${surface.key}');
      }
    }
    for (final text in ['primary', 'secondary', 'link']) {
      expect(contrast(texts[text]!, AppColors.colorTint),
          greaterThanOrEqualTo(4.5),
          reason: '$text on a selected item');
    }
  });

  test('cards and selected items stand out', () {
    expect(contrast(AppColors.colorSurface, AppColors.colorBackground),
        greaterThan(1.2));
    expect(contrast(AppColors.colorTint, AppColors.colorSurface),
        greaterThan(1.3));
    expect(contrast(AppColors.colorTint, AppColors.colorBackground),
        greaterThan(1.08));
  });
}
