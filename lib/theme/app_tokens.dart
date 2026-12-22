import 'package:flutter/material.dart';

abstract final class AppColors {
  static const primary = Color(0xFF245C43);
  static const secondary = Color(0xFF6D9B75);
  static const mint = Color(0xFFDDEBDD);
  static const background = Color(0xFFF7F7F0);
  static const accent = Color(0xFFE8A95B);
  static const forestHighlight = Color(0xFF367451);
  static const warmSurface = Color(0xFFFFF3E2);

  static const surface = Colors.white;
  static const text = Color(0xFF202B25);
  static const mutedText = Color(0xFF53645A);
  static const outline = Color(0xFF718076);
  static const outlineVariant = Color(0xFFD9E2D9);
  static const error = Color(0xFFB3261E);
  static const errorSurface = Color(0xFFFCE8E6);
  static const disabledSurface = Color(0xFFE4EAE4);
}

abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
}

abstract final class AppRadius {
  static const dialogCorner = Radius.circular(24);
  static const input = BorderRadius.all(Radius.circular(12));
  static const card = BorderRadius.all(Radius.circular(16));
  static const dialog = BorderRadius.all(dialogCorner);
  static const pill = BorderRadius.all(Radius.circular(999));
}

abstract final class AppSize {
  static const double tapTarget = 48;
  static const double buttonHeight = 52;
  static const double icon = 24;
  static const double statusIcon = 32;
  static const double navigationWidth = 620;
  static const double expandedNavigationWidth = 780;
  static const double formWidth = 480;
  static const double listWidth = 680;
  static const double workspaceWidth = 1080;
  static const double illustrationWidth = 560;
  static const double featuredCardWidth = 300;
}

abstract final class AppElevation {
  static const double flat = 0;
  static const double card = 1;
  static const double overlay = 3;
}

abstract final class AppInteraction {
  static const double focusWidth = 2;
  static const double hoverOpacity = 0.08;
  static const double focusOpacity = 0.16;
  static const double pressedOpacity = 0.12;

  static WidgetStateProperty<BorderSide?> focusSide(
    Color color, {
    Color? outline,
  }) => WidgetStateProperty.resolveWith((states) {
    if (states.contains(WidgetState.focused)) {
      return BorderSide(color: color, width: focusWidth);
    }
    return outline == null ? BorderSide.none : BorderSide(color: outline);
  });

  static WidgetStateProperty<Color?> overlay(Color foreground) =>
      WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) {
          return foreground.withValues(alpha: pressedOpacity);
        }
        if (states.contains(WidgetState.focused)) {
          return foreground.withValues(alpha: focusOpacity);
        }
        if (states.contains(WidgetState.hovered)) {
          return foreground.withValues(alpha: hoverOpacity);
        }
        return null;
      });

  static Duration duration(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}
