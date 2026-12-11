import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

abstract final class AppTextStyles {
  static final TextStyle display = GoogleFonts.inter(
    fontSize: 28,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static final TextStyle headline = GoogleFonts.inter(
    fontSize: 22,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static final TextStyle title = GoogleFonts.inter(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static final TextStyle body = GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
  );

  static final TextStyle bodySmall = GoogleFonts.inter(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
  );

  static final TextStyle label = GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
  );

  static final TextStyle button = GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.surface,
  );

  static final TextTheme textTheme = ThemeData()
      .textTheme
      .apply(fontFamily: GoogleFonts.inter().fontFamily)
      .copyWith(
        displayLarge: display,
        displayMedium: display.copyWith(fontSize: 26),
        displaySmall: display.copyWith(fontSize: 24),
        headlineLarge: headline,
        headlineMedium: headline.copyWith(fontSize: 20),
        headlineSmall: headline.copyWith(fontSize: 18),
        titleLarge: title,
        titleMedium: title.copyWith(fontSize: 14),
        titleSmall: label,
        bodyLarge: body,
        bodyMedium: body,
        bodySmall: bodySmall,
        labelLarge: label,
        labelMedium: label.copyWith(fontSize: 12),
        labelSmall: label.copyWith(fontSize: 11, fontWeight: FontWeight.w500),
      );
}
