import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

abstract final class AppTextStyles {
  static const double size9 = 9;
  static const double size10 = 10;
  static const double size11 = 11;
  static const double size12 = 12;
  static const double size13 = 13;
  static const double size14 = 14;
  static const double size15 = 15;
  static const double size16 = 16;
  static const double size17 = 17;
  static const double size18 = 18;
  static const double size19 = 19;
  static const double size20 = 20;
  static const double size21 = 21;
  static const double size22 = 22;
  static const double size23 = 23;
  static const double size24 = 24;
  static const double size25 = 25;
  static const double size26 = 26;
  static const double size27 = 27;
  static const double size28 = 28;
  static const double size32 = 32;
  static const double size36 = 36;

  static const FontWeight weightRegular = FontWeight.w400;
  static const FontWeight weightMedium = FontWeight.w500;
  static const FontWeight weightSemiBold = FontWeight.w600;
  static const FontWeight weightBold = FontWeight.w700;
  static const FontWeight weightExtraBold = FontWeight.w800;

  static final TextStyle display = GoogleFonts.inter(
    fontSize: size28,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static final TextStyle headline = GoogleFonts.inter(
    fontSize: size22,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static final TextStyle title = GoogleFonts.inter(
    fontSize: size16,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static final TextStyle body = GoogleFonts.inter(
    fontSize: size14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
  );

  static final TextStyle bodySmall = GoogleFonts.inter(
    fontSize: size12,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
  );

  static final TextStyle label = GoogleFonts.inter(
    fontSize: size13,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
  );

  static final TextStyle button = GoogleFonts.inter(
    fontSize: size14,
    fontWeight: FontWeight.w600,
    color: AppColors.surface,
  );

  static final TextStyle textButton = label.copyWith(
    fontSize: size14,
    fontWeight: FontWeight.w600,
  );

  static final TextStyle screenTitle = headline.copyWith(
    fontSize: size22,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );

  static final TextStyle sectionHeading = title.copyWith(
    fontSize: size18,
    fontWeight: FontWeight.w600,
    height: 1.25,
  );

  static final TextStyle employeeSectionHeading = title.copyWith(
    fontSize: size17,
    fontWeight: FontWeight.w600,
    height: 1.25,
  );

  static final TextStyle cardTitle = body.copyWith(
    fontSize: size15,
    fontWeight: FontWeight.w500,
    height: 1.3,
  );

  static final TextStyle tab = body.copyWith(fontSize: size14);

  static final TextStyle status = bodySmall.copyWith(
    fontWeight: FontWeight.w500,
    height: 1.2,
  );

  static final TextTheme textTheme = ThemeData()
      .textTheme
      .apply(fontFamily: GoogleFonts.inter().fontFamily)
      .copyWith(
        displayLarge: display,
        displayMedium: display.copyWith(fontSize: size26),
        displaySmall: display.copyWith(fontSize: size24),
        headlineLarge: headline,
        headlineMedium: headline.copyWith(fontSize: size20),
        headlineSmall: headline.copyWith(fontSize: size18),
        titleLarge: title,
        titleMedium: title.copyWith(fontSize: size14),
        titleSmall: label,
        bodyLarge: body,
        bodyMedium: body,
        bodySmall: bodySmall,
        labelLarge: label,
        labelMedium: label.copyWith(fontSize: size12),
        labelSmall:
            label.copyWith(fontSize: size11, fontWeight: FontWeight.w500),
      );
}
