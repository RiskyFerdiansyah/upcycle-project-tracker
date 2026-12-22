import 'package:flutter/material.dart';

import 'app_tokens.dart';

/// One local variable font covers all approved weights, including on the web.
abstract final class AppTypography {
  static const family = 'Plus Jakarta Sans';
  static const display = TextStyle(
    color: AppColors.primary,
    fontSize: 32,
    height: 40 / 32,
    fontWeight: FontWeight.w700,
  );
  static const pageTitle = TextStyle(
    color: AppColors.primary,
    fontSize: 24,
    height: 32 / 24,
    fontWeight: FontWeight.w700,
  );
  static const sectionTitle = TextStyle(
    fontSize: 20,
    height: 28 / 20,
    fontWeight: FontWeight.w600,
  );
  static const cardTitle = TextStyle(
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w600,
  );
  static const body = TextStyle(
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w400,
  );
  static const bodyCompact = TextStyle(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w400,
  );
  static const label = TextStyle(
    fontSize: 12,
    height: 18 / 12,
    fontWeight: FontWeight.w600,
  );
  static const supporting = TextStyle(
    color: AppColors.mutedText,
    fontSize: 12,
    height: 18 / 12,
    fontWeight: FontWeight.w400,
  );
  static final validation = supporting.copyWith(color: AppColors.error);
  static const button = TextStyle(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w600,
  );

  static const textTheme = TextTheme(
    displaySmall: display,
    headlineSmall: pageTitle,
    titleLarge: sectionTitle,
    titleMedium: cardTitle,
    titleSmall: button,
    bodyLarge: body,
    bodyMedium: bodyCompact,
    bodySmall: supporting,
    labelLarge: button,
    labelMedium: label,
    labelSmall: label,
  );
}
