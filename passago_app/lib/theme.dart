import 'package:flutter/material.dart';

/// PassaGo visual tokens from the Stitch design system.
@immutable
class PassaGoColors extends ThemeExtension<PassaGoColors> {
  const PassaGoColors({
    required this.plum,
    required this.magenta,
    required this.pink,
    required this.ink,
    required this.body,
    required this.muted,
    required this.canvas,
    required this.page,
    required this.surface,
    required this.surfaceContainer,
    required this.surfaceContainerHigh,
    required this.surfaceContainerHighest,
    required this.tint,
    required this.border,
    required this.borderSoft,
    required this.disabledFill,
    required this.dangerFill,
    required this.dangerText,
    required this.successFill,
    required this.successText,
    required this.scanBackdrop,
    required this.scanSurface,
  });

  final Color plum;
  final Color magenta;
  final Color pink;
  final Color ink;
  final Color body;
  final Color muted;
  final Color canvas;
  final Color page;
  final Color surface;
  final Color surfaceContainer;
  final Color surfaceContainerHigh;
  final Color surfaceContainerHighest;
  final Color tint;
  final Color border;
  final Color borderSoft;
  final Color disabledFill;
  final Color dangerFill;
  final Color dangerText;
  final Color successFill;
  final Color successText;
  final Color scanBackdrop;
  final Color scanSurface;

  static const light = PassaGoColors(
    plum: Color(0xFF410332),
    magenta: Color(0xFFD4047F),
    pink: Color(0xFFFF59CC),
    ink: Color(0xFF1A0B16),
    body: Color(0xFF51434A),
    muted: Color(0xFF83737A),
    canvas: Color(0xFFFFFFFF),
    page: Color(0xFFFBF9F6),
    surface: Color(0xFFF5F3F0),
    surfaceContainer: Color(0xFFEFEEEB),
    surfaceContainerHigh: Color(0xFFEAE8E5),
    surfaceContainerHighest: Color(0xFFE4E2DF),
    tint: Color(0xFFFFD8EC),
    border: Color(0xFFD5C1CA),
    borderSoft: Color(0xFFECE7EB),
    disabledFill: Color(0xFFF0EFEF),
    dangerFill: Color(0xFFFFDAD6),
    dangerText: Color(0xFF93000A),
    successFill: Color(0xFFCCEDB0),
    successText: Color(0xFF334E21),
    scanBackdrop: Color(0xFF1A0B16),
    scanSurface: Color(0xFF30312F),
  );

  static const dark = PassaGoColors(
    plum: Color(0xFFFFAede),
    magenta: Color(0xFFFF70BB),
    pink: Color(0xFFFFA3D2),
    ink: Color(0xFFF5EFF3),
    body: Color(0xFFD7C8D1),
    muted: Color(0xFFB2A3AC),
    canvas: Color(0xFF1F151C),
    page: Color(0xFF140D12),
    surface: Color(0xFF261A22),
    surfaceContainer: Color(0xFF2D2029),
    surfaceContainerHigh: Color(0xFF352530),
    surfaceContainerHighest: Color(0xFF40303B),
    tint: Color(0xFF5B2848),
    border: Color(0xFF503B49),
    borderSoft: Color(0xFF352530),
    disabledFill: Color(0xFF352530),
    dangerFill: Color(0xFF4A1A20),
    dangerText: Color(0xFFFFB4AB),
    successFill: Color(0xFF334E21),
    successText: Color(0xFFCCEDB0),
    scanBackdrop: Color(0xFF140D12),
    scanSurface: Color(0xFF1F151C),
  );

  @override
  PassaGoColors copyWith({
    Color? plum,
    Color? magenta,
    Color? pink,
    Color? ink,
    Color? body,
    Color? muted,
    Color? canvas,
    Color? page,
    Color? surface,
    Color? surfaceContainer,
    Color? surfaceContainerHigh,
    Color? surfaceContainerHighest,
    Color? tint,
    Color? border,
    Color? borderSoft,
    Color? disabledFill,
    Color? dangerFill,
    Color? dangerText,
    Color? successFill,
    Color? successText,
    Color? scanBackdrop,
    Color? scanSurface,
  }) {
    return PassaGoColors(
      plum: plum ?? this.plum,
      magenta: magenta ?? this.magenta,
      pink: pink ?? this.pink,
      ink: ink ?? this.ink,
      body: body ?? this.body,
      muted: muted ?? this.muted,
      canvas: canvas ?? this.canvas,
      page: page ?? this.page,
      surface: surface ?? this.surface,
      surfaceContainer: surfaceContainer ?? this.surfaceContainer,
      surfaceContainerHigh: surfaceContainerHigh ?? this.surfaceContainerHigh,
      surfaceContainerHighest:
          surfaceContainerHighest ?? this.surfaceContainerHighest,
      tint: tint ?? this.tint,
      border: border ?? this.border,
      borderSoft: borderSoft ?? this.borderSoft,
      disabledFill: disabledFill ?? this.disabledFill,
      dangerFill: dangerFill ?? this.dangerFill,
      dangerText: dangerText ?? this.dangerText,
      successFill: successFill ?? this.successFill,
      successText: successText ?? this.successText,
      scanBackdrop: scanBackdrop ?? this.scanBackdrop,
      scanSurface: scanSurface ?? this.scanSurface,
    );
  }

  @override
  PassaGoColors lerp(ThemeExtension<PassaGoColors>? other, double t) {
    if (other is! PassaGoColors) return this;
    return PassaGoColors(
      plum: Color.lerp(plum, other.plum, t)!,
      magenta: Color.lerp(magenta, other.magenta, t)!,
      pink: Color.lerp(pink, other.pink, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      body: Color.lerp(body, other.body, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      page: Color.lerp(page, other.page, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceContainer:
          Color.lerp(surfaceContainer, other.surfaceContainer, t)!,
      surfaceContainerHigh:
          Color.lerp(surfaceContainerHigh, other.surfaceContainerHigh, t)!,
      surfaceContainerHighest: Color.lerp(
          surfaceContainerHighest, other.surfaceContainerHighest, t)!,
      tint: Color.lerp(tint, other.tint, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderSoft: Color.lerp(borderSoft, other.borderSoft, t)!,
      disabledFill: Color.lerp(disabledFill, other.disabledFill, t)!,
      dangerFill: Color.lerp(dangerFill, other.dangerFill, t)!,
      dangerText: Color.lerp(dangerText, other.dangerText, t)!,
      successFill: Color.lerp(successFill, other.successFill, t)!,
      successText: Color.lerp(successText, other.successText, t)!,
      scanBackdrop: Color.lerp(scanBackdrop, other.scanBackdrop, t)!,
      scanSurface: Color.lerp(scanSurface, other.scanSurface, t)!,
    );
  }
}

extension PassaGoThemeContext on BuildContext {
  PassaGoColors get pg => Theme.of(this).extension<PassaGoColors>()!;
}

/// Shape tokens shared by the app's custom components.
class PG {
  static const radius = 12.0;
  static const radiusSmall = 8.0;
}

ThemeData buildTheme(Brightness brightness) {
  final colors =
      brightness == Brightness.dark ? PassaGoColors.dark : PassaGoColors.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: brightness == Brightness.dark
        ? const Color(0xFFFFAede)
        : const Color(0xFF410332),
    onPrimary:
        brightness == Brightness.dark ? const Color(0xFF3B002D) : Colors.white,
    secondary: colors.magenta,
    onSecondary:
        brightness == Brightness.dark ? const Color(0xFF3E0021) : Colors.white,
    error: brightness == Brightness.dark
        ? const Color(0xFFFFB4AB)
        : const Color(0xFFBA1A1A),
    onError:
        brightness == Brightness.dark ? const Color(0xFF690005) : Colors.white,
    surface: colors.canvas,
    onSurface: colors.ink,
    surfaceContainerHighest: colors.surfaceContainerHighest,
    onSurfaceVariant: colors.body,
    outline: colors.muted,
    outlineVariant: colors.borderSoft,
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: brightness == Brightness.dark
        ? const Color(0xFFF2F0ED)
        : const Color(0xFF30312F),
    onInverseSurface:
        brightness == Brightness.dark ? const Color(0xFF30312F) : Colors.white,
    inversePrimary:
        brightness == Brightness.dark ? const Color(0xFF8D4674) : colors.plum,
    surfaceTint: colors.plum,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    extensions: [colors],
    scaffoldBackgroundColor: colors.page,
    textTheme: Typography.material2021().black.apply(
          bodyColor: colors.body,
          displayColor: colors.ink,
        ),
    dividerColor: colors.borderSoft,
    appBarTheme: AppBarTheme(
      backgroundColor: colors.canvas,
      foregroundColor: colors.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: brightness == Brightness.dark
          ? colors.surfaceContainerHighest
          : colors.body,
      contentTextStyle: TextStyle(color: colors.ink),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.canvas,
      hintStyle: TextStyle(color: colors.muted),
      labelStyle: TextStyle(color: colors.body),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(PG.radius),
        borderSide: BorderSide(color: colors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(PG.radius),
        borderSide: BorderSide(color: colors.magenta, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(PG.radius),
        borderSide: BorderSide(color: scheme.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(PG.radius),
        borderSide: BorderSide(color: scheme.error, width: 2),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? colors.canvas
            : colors.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? colors.magenta
            : colors.surface,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? colors.magenta
            : colors.border,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? colors.magenta : null,
      ),
      side: BorderSide(color: colors.border, width: 1.5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PG.radiusSmall),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.canvas,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.canvas,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.borderSoft),
      ),
    ),
  );
}
