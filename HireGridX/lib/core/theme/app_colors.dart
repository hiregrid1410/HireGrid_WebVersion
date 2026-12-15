import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // ===========================================================================
  // LIGHT THEME PALETTE (Slate + Emerald Green + Semantic Red)
  // ===========================================================================
  static const Color forestGreen = Color(0xFF16A34A); // Primary Green #16A34A
  static const Color warmCream = Color(0xFFF8FAFC); // Main Background #F8FAFC
  static const Color sandBeige = Color(0xFFF1F5F9); // Secondary Surface #F1F5F9
  static const Color slateCharcoal = Color(0xFF0F172A); // Primary Text #0F172A
  static const Color surfaceWhite = Color(0xFFFFFFFF); // Main Surface / Cards #FFFFFF
  static const Color mutedSlate = Color(0xFF64748B); // Secondary Text #64748B
  static const Color softBeigeGrey = Color(0xFFE2E8F0); // Default Border #E2E8F0
  static const Color paleMint = Color(0xFFDCFCE7); // Light Green #DCFCE7
  static const Color subtleGreenBg = Color(0xFFF0FDF4); // Subtle Green Bg #F0FDF4
  static const Color deepForestGreen = Color(0xFF15803D); // Primary Hover #15803D
  static const Color primaryActive = Color(0xFF166534); // Primary Active #166534
  static const Color lightGrey = Color(0xFFE2E8F0); // Tertiary Surface #E2E8F0
  static const Color greyDisabled = Color(0xFF94A3B8); // Muted Text #94A3B8
  static const Color textDisabled = Color(0xFFCBD5E1); // Disabled Text #CBD5E1
  static const Color borderStrong = Color(0xFFCBD5E1); // Strong Border #CBD5E1
  static const Color success = Color(0xFF16A34A); // Success #16A34A
  static const Color warning = Color(0xFFD97706); // Warning #D97706
  static const Color error = Color(0xFFDC2626); // Danger Red #DC2626
  static const Color dangerHover = Color(0xFFB91C1C); // Danger Hover #B91C1C
  static const Color dangerActive = Color(0xFF991B1B); // Danger Active #991B1B
  static const Color dangerLightBg = Color(0xFFFEE2E2); // Light Red Bg #FEE2E2
  static const Color dangerSubtleBg = Color(0xFFFEF2F2); // Subtle Red Bg #FEF2F2

  // ===========================================================================
  // SEMANTIC ALIASES FOR COMPONENT COMPATIBILITY
  // ===========================================================================
  static const Color bgBase = warmCream;
  static const Color bgGradientStart = warmCream;
  static const Color bgGradientEnd = warmCream;

  // Surfaces
  static const Color surfaceCard = surfaceWhite;
  static const Color surfaceCardElevated = surfaceWhite;
  static const Color surfaceInput = surfaceWhite;
  static const Color borderSubtle = softBeigeGrey;

  // Primary Green Accents
  static const Color primaryGreen = forestGreen;
  static const Color primaryGreenDark = deepForestGreen;
  static const Color primaryGreenLight = paleMint;

  // Secondary Accents
  static const Color accentYellow = sandBeige;
  static const Color accentYellowDeep = sandBeige;

  // Blue / Dark Slate Mappings
  static const Color deepBlue = forestGreen;
  static const Color deepBlueSlate = forestGreen;

  // Typography Colors
  static const Color textPrimary = slateCharcoal;
  static const Color textSecondary = mutedSlate;
  static const Color textMuted = greyDisabled;

  // Functional Status Colors
  static const Color danger = error;
  static const Color info = forestGreen;

  // Custom Gradients
  static const LinearGradient greenGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [forestGreen, deepForestGreen],
  );

  static const LinearGradient heroBlueGreenGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [paleMint, warmCream],
  );

  static const LinearGradient premiumGoldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [sandBeige, warmCream],
  );

  static const LinearGradient cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [surfaceWhite, surfaceWhite],
  );

  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [forestGreen, sandBeige],
  );
}

extension AppThemeColors on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get bgColor => isDark ? const Color(0xFF0B1220) : AppColors.warmCream;
  Color get cardColor => isDark ? const Color(0xFF111C2E) : AppColors.surfaceCard;
  Color get cardColorElevated => isDark ? const Color(0xFF172438) : AppColors.sandBeige;
  Color get tertiarySurface => isDark ? const Color(0xFF1E293B) : AppColors.lightGrey;
  Color get inputColor => isDark ? const Color(0xFF172438) : AppColors.surfaceInput;
  Color get borderColor => isDark ? const Color(0xFF263449) : AppColors.borderSubtle;
  Color get borderStrong => isDark ? const Color(0xFF334155) : AppColors.borderStrong;
  Color get textPrimary => isDark ? const Color(0xFFF8FAFC) : AppColors.textPrimary;
  Color get textSecondary => isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;
  Color get textMuted => isDark ? const Color(0xFF64748B) : AppColors.textMuted;
  Color get primaryGreen => isDark ? const Color(0xFF22C55E) : AppColors.forestGreen;
  Color get primaryGreenLight => isDark ? const Color(0xFF142D29) : AppColors.paleMint;
  Color get dangerColor => isDark ? const Color(0xFFF87171) : AppColors.error;
  Color get dangerSubtleBg => isDark ? const Color(0xFF29171D) : AppColors.dangerSubtleBg;
  Color get activeTabBg => isDark ? const Color(0xFF142D29) : const Color(0xFFDCFCE7);
}
