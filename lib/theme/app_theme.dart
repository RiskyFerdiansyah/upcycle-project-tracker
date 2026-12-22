import 'package:flutter/material.dart';

import 'app_tokens.dart';
import 'app_typography.dart';

export 'app_tokens.dart';

abstract final class AppTheme {
  static final light = _buildLight();

  static ThemeData _buildLight() {
    final colors = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      onPrimary: AppColors.surface,
      primaryContainer: AppColors.mint,
      onPrimaryContainer: AppColors.text,
      secondary: AppColors.secondary,
      onSecondary: AppColors.text,
      secondaryContainer: AppColors.mint,
      onSecondaryContainer: AppColors.text,
      tertiary: AppColors.accent,
      onTertiary: AppColors.text,
      tertiaryContainer: AppColors.accent,
      onTertiaryContainer: AppColors.text,
      surface: AppColors.surface,
      surfaceContainerLowest: AppColors.surface,
      surfaceContainerLow: AppColors.background,
      surfaceContainer: AppColors.background,
      surfaceContainerHigh: AppColors.disabledSurface,
      surfaceContainerHighest: AppColors.disabledSurface,
      onSurface: AppColors.text,
      onSurfaceVariant: AppColors.mutedText,
      outline: AppColors.outline,
      outlineVariant: AppColors.outlineVariant,
      error: AppColors.error,
      onError: AppColors.surface,
      errorContainer: AppColors.errorSurface,
      onErrorContainer: AppColors.error,
      inverseSurface: AppColors.text,
      onInverseSurface: AppColors.surface,
      inversePrimary: AppColors.mint,
      surfaceTint: Colors.transparent,
    );

    final primaryButton = _button(
      FilledButton.styleFrom(
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        disabledBackgroundColor: AppColors.disabledSurface,
        disabledForegroundColor: colors.onSurfaceVariant,
      ),
      foreground: colors.onPrimary,
      height: AppSize.buttonHeight,
    );

    final baseTheme = ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      scaffoldBackgroundColor: AppColors.background,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      fontFamily: AppTypography.family,
      textTheme: AppTypography.textTheme,
      focusColor: colors.primary.withValues(alpha: AppInteraction.focusOpacity),
    );
    final text = baseTheme.textTheme;

    return baseTheme.copyWith(
      appBarTheme: AppBarThemeData(
        backgroundColor: AppColors.background,
        foregroundColor: colors.primary,
        elevation: AppElevation.flat,
        scrolledUnderElevation: AppElevation.card,
        titleTextStyle: text.titleLarge!.copyWith(color: colors.primary),
      ),
      filledButtonTheme: FilledButtonThemeData(style: primaryButton),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: primaryButton.copyWith(
          elevation: const WidgetStatePropertyAll(AppElevation.card),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: _button(
          OutlinedButton.styleFrom(
            foregroundColor: colors.primary,
            disabledForegroundColor: colors.onSurfaceVariant,
          ),
          foreground: colors.primary,
          height: AppSize.buttonHeight,
          outline: colors.outline,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: _button(
          TextButton.styleFrom(foregroundColor: colors.primary),
          foreground: colors.primary,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size.square(AppSize.tapTarget),
          foregroundColor: colors.primary,
          shape: const CircleBorder(),
        ).copyWith(side: AppInteraction.focusSide(colors.primary)),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: colors.surface,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        contentPadding: const EdgeInsets.all(AppSpacing.lg),
        constraints: const BoxConstraints(minHeight: AppSize.tapTarget),
        prefixIconColor: colors.onSurfaceVariant,
        helperStyle: text.bodySmall,
        errorStyle: text.bodySmall!.merge(AppTypography.validation),
        errorMaxLines: 3,
        helperMaxLines: 3,
        border: _inputBorder(colors.outline),
        enabledBorder: _inputBorder(colors.outline),
        focusedBorder: _inputBorder(colors.primary, AppInteraction.focusWidth),
        errorBorder: _inputBorder(colors.error),
        focusedErrorBorder: _inputBorder(
          colors.error,
          AppInteraction.focusWidth,
        ),
      ),
      searchBarTheme: SearchBarThemeData(
        backgroundColor: WidgetStatePropertyAll(colors.surface),
        elevation: const WidgetStatePropertyAll(AppElevation.flat),
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: AppRadius.input),
        ),
        side: AppInteraction.focusSide(colors.primary, outline: colors.outline),
        constraints: const BoxConstraints(minHeight: AppSize.buttonHeight),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        ),
        textStyle: WidgetStatePropertyAll(text.bodyLarge),
        hintStyle: WidgetStatePropertyAll(
          text.bodyLarge!.copyWith(color: colors.onSurfaceVariant),
        ),
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: AppElevation.card,
        margin: const EdgeInsets.only(bottom: AppSpacing.md),
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.card,
          side: BorderSide(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colors.surface,
        selectedColor: colors.primaryContainer,
        secondarySelectedColor: colors.primaryContainer,
        disabledColor: AppColors.disabledSurface,
        labelStyle: text.labelMedium!.copyWith(color: colors.onSurface),
        secondaryLabelStyle: text.labelMedium!.copyWith(
          color: colors.onPrimaryContainer,
        ),
        checkmarkColor: colors.primary,
        showCheckmark: true,
        side: WidgetStateBorderSide.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return BorderSide(
              color: colors.primary,
              width: AppInteraction.focusWidth,
            );
          }
          return BorderSide(color: colors.outline);
        }),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.pill),
        padding: const EdgeInsets.all(AppSpacing.xs),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        elevation: AppElevation.overlay,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.dialog),
        titleTextStyle: text.titleLarge!.copyWith(color: colors.onSurface),
        contentTextStyle: text.bodyLarge,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        modalBackgroundColor: colors.surface,
        modalElevation: AppElevation.overlay,
        showDragHandle: true,
        dragHandleColor: colors.outline,
        constraints: const BoxConstraints(maxWidth: AppSize.navigationWidth),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: AppRadius.dialogCorner),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colors.inverseSurface,
        contentTextStyle: text.bodyMedium!.copyWith(
          color: colors.onInverseSurface,
        ),
        actionTextColor: colors.inversePrimary,
        closeIconColor: colors.onInverseSurface,
        behavior: SnackBarBehavior.fixed,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colors.primary,
        linearTrackColor: colors.primaryContainer,
        circularTrackColor: colors.primaryContainer,
        stopIndicatorColor: colors.primary,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.surface,
        indicatorColor: colors.primaryContainer,
        indicatorShape: const StadiumBorder(),
        labelTextStyle: WidgetStatePropertyAll(text.labelMedium),
      ),
    );
  }

  static OutlineInputBorder _inputBorder(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: AppRadius.input,
        borderSide: BorderSide(color: color, width: width),
      );

  static ButtonStyle _button(
    ButtonStyle base, {
    required Color foreground,
    double height = AppSize.tapTarget,
    Color? outline,
  }) => base.copyWith(
    minimumSize: WidgetStatePropertyAll(Size(AppSize.tapTarget, height)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
    ),
    shape: const WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: AppRadius.input),
    ),
    overlayColor: AppInteraction.overlay(foreground),
    side: AppInteraction.focusSide(foreground, outline: outline),
  );
}
