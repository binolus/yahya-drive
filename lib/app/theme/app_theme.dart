import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/platform/app_platform.dart';
import 'tokens.dart';

/// Material themed to DESIGN.md: neutral surfaces, one accent, IBM Plex
/// Sans, flat cards and modest corners.
abstract final class AppTheme {
  static const String fontFamily = 'IBMPlexSans';

  /// The accent choices in Settings, paired so each stays legible on its
  /// own surface. Index 0 is the palette Yahya Drive shipped with.
  static const List<Color> accents = [
    Color(0xFF2356E0), // Blue
    Color(0xFF12805C), // Green
    Color(0xFF8B4CB8), // Purple
    Color(0xFFB35B12), // Amber
    Color(0xFFC13535), // Red
  ];
  static const List<Color> darkAccents = [
    Color(0xFF8FA9FF),
    Color(0xFF6CD3A4),
    Color(0xFFD6A6FF),
    Color(0xFFFFC46B),
    Color(0xFFFF9E94),
  ];

  static Color accentAt(
    int index, {
    required bool dark,
    DesignPreset preset = DesignPreset.yahya,
  }) {
    final i = index % accents.length;
    if (i == 0) {
      return switch (preset) {
        DesignPreset.yahya => dark ? darkAccents[0] : accents[0],
        DesignPreset.ibm => dark ? const Color(0xFF4589FF) : const Color(0xFF0F62FE),
        DesignPreset.linear => dark ? const Color(0xFF828FFF) : const Color(0xFF5E6AD2),
        DesignPreset.cal => dark ? const Color(0xFFFFFFFF) : const Color(0xFF111111),
      };
    }
    final list = dark ? darkAccents : accents;
    return list[i];
  }

  static AppColors _palette(DesignPreset preset, {required bool dark}) => switch ((preset, dark)) {
    (DesignPreset.yahya, false) => AppColors.light,
    (DesignPreset.yahya, true) => AppColors.dark,
    (DesignPreset.ibm, false) => const AppColors(
      bg: Color(0xFFFFFFFF),
      surface: Color(0xFFF4F4F4),
      surface2: Color(0xFFE0E0E0),
      line: Color(0xFFD0D0D0),
      text: Color(0xFF161616),
      text2: Color(0xFF525252),
      text3: Color(0xFF6F6F6F),
      accent: Color(0xFF0F62FE),
      accentSoft: Color(0xFFEDF5FF),
      success: Color(0xFF198038),
      danger: Color(0xFFDA1E28),
    ),
    (DesignPreset.ibm, true) => const AppColors(
      bg: Color(0xFF161616),
      surface: Color(0xFF262626),
      surface2: Color(0xFF393939),
      line: Color(0xFF4C4C4C),
      text: Color(0xFFF4F4F4),
      text2: Color(0xFFC6C6C6),
      text3: Color(0xFF8D8D8D),
      accent: Color(0xFF4589FF),
      accentSoft: Color(0xFF002D9C),
      success: Color(0xFF42BE65),
      danger: Color(0xFFFA4D56),
    ),
    (DesignPreset.linear, false) => const AppColors(
      bg: Color(0xFFFFFFFF),
      surface: Color(0xFFF6F7F7),
      surface2: Color(0xFFECEEEF),
      line: Color(0xFFE2E4E8),
      text: Color(0xFF101114),
      text2: Color(0xFF5C616B),
      text3: Color(0xFF7B808A),
      accent: Color(0xFF5E6AD2),
      accentSoft: Color(0xFFEEF0FC),
      success: Color(0xFF27A644),
      danger: Color(0xFFD9383A),
    ),
    (DesignPreset.linear, true) => const AppColors(
      bg: Color(0xFF010102),
      surface: Color(0xFF0F1011),
      surface2: Color(0xFF18191A),
      line: Color(0xFF23252A),
      text: Color(0xFFF7F8F8),
      text2: Color(0xFF9CA2AC),
      text3: Color(0xFF737882),
      accent: Color(0xFF828FFF),
      accentSoft: Color(0xFF1D2142),
      success: Color(0xFF34B956),
      danger: Color(0xFFF26D66),
    ),
    (DesignPreset.cal, false) => const AppColors(
      bg: Color(0xFFFFFFFF),
      surface: Color(0xFFF8F9FA),
      surface2: Color(0xFFF3F4F6),
      line: Color(0xFFE5E7EB),
      text: Color(0xFF111111),
      text2: Color(0xFF525866),
      text3: Color(0xFF717784),
      accent: Color(0xFF111111),
      accentSoft: Color(0xFFECEEF2),
      success: Color(0xFF0F8A5F),
      danger: Color(0xFFDC2626),
    ),
    (DesignPreset.cal, true) => const AppColors(
      bg: Color(0xFF101010),
      surface: Color(0xFF1A1A1A),
      surface2: Color(0xFF262626),
      line: Color(0xFF303030),
      text: Color(0xFFFFFFFF),
      text2: Color(0xFFA1A1AA),
      text3: Color(0xFF7A7A85),
      accent: Color(0xFFFFFFFF),
      accentSoft: Color(0xFF28282B),
      success: Color(0xFF34D399),
      danger: Color(0xFFF87171),
    ),
  };

  static ThemeData light({
    int accentIndex = 0,
    bool compact = false,
    DesignPreset preset = DesignPreset.yahya,
  }) {
    final base = _palette(preset, dark: false);
    final accent = accentAt(accentIndex, dark: false, preset: preset);
    return _build(
      base.copyWith(
        accent: accent,
        accentSoft: accentIndex % accents.length == 0
            ? base.accentSoft
            : Color.lerp(accent, base.surface, 0.86)!,
      ),
      Brightness.light,
      compact: compact,
      radii: AppRadii.forPreset(preset),
    );
  }

  static ThemeData dark({
    int accentIndex = 0,
    bool trueBlack = false,
    bool compact = false,
    DesignPreset preset = DesignPreset.yahya,
  }) {
    final base = _palette(preset, dark: true);
    final surfaces = trueBlack
        ? base.copyWith(
            bg: Colors.black,
            surface: const Color(0xFF080808),
            surface2: const Color(0xFF141414),
            line: const Color(0xFF242424),
          )
        : base;
    final accent = accentAt(accentIndex, dark: true, preset: preset);
    return _build(
      surfaces.copyWith(
        accent: accent,
        accentSoft: accentIndex % accents.length == 0 && !trueBlack
            ? base.accentSoft
            : Color.lerp(accent, surfaces.surface, 0.82)!,
      ),
      Brightness.dark,
      compact: compact,
      radii: AppRadii.forPreset(preset),
    );
  }

  static TextTheme _text(AppColors c) {
    TextStyle style(double size, FontWeight weight, double height, [Color? color]) =>
        TextStyle(
          fontFamily: fontFamily,
          fontSize: size,
          fontWeight: weight,
          height: height / size,
          color: color ?? c.text,
          letterSpacing: 0,
        );
    return TextTheme(
      displaySmall: style(32, FontWeight.w600, 38),
      headlineMedium: style(28, FontWeight.w600, 34),
      headlineSmall: style(24, FontWeight.w600, 30),
      titleLarge: style(18, FontWeight.w600, 24),
      titleMedium: style(17, FontWeight.w600, 24),
      titleSmall: style(15, FontWeight.w500, 20),
      bodyLarge: style(15, FontWeight.w400, 22),
      bodyMedium: style(14, FontWeight.w400, 20, c.text2),
      bodySmall: style(13, FontWeight.w400, 18, c.text2),
      labelLarge: style(15, FontWeight.w600, 20),
      labelMedium: style(13, FontWeight.w600, 18, c.text2),
      labelSmall: style(12, FontWeight.w500, 16, c.text2),
    );
  }

  static ThemeData _build(
    AppColors c,
    Brightness brightness, {
    required bool compact,
    required AppRadii radii,
  }) {
    final isDark = brightness == Brightness.dark;
    final text = _text(c);
    final lightAccent = c.accent.computeLuminance() > 0.45;

    final onPrimaryContainer = isDark
        ? (c.accentSoft.computeLuminance() > 0.45 ? const Color(0xFF111111) : c.text)
        : Color.lerp(c.accent, c.text, 0.45)!;
    final inversePrimary = isDark
        ? Color.lerp(c.accent, const Color(0xFF111111), lightAccent ? 0.85 : 0.55)!
        : Color.lerp(c.accent, Colors.white, 0.68)!;

    final scheme = ColorScheme(
      brightness: brightness,
      primary: c.accent,
      onPrimary: lightAccent ? const Color(0xFF111111) : Colors.white,
      primaryContainer: c.accentSoft,
      onPrimaryContainer: onPrimaryContainer,
      secondary: c.text2,
      onSecondary: c.surface,
      secondaryContainer: c.surface2,
      onSecondaryContainer: c.text,
      tertiary: c.success,
      onTertiary: Colors.white,
      error: c.danger,
      onError: isDark ? const Color(0xFF3A0B0B) : Colors.white,
      errorContainer: isDark ? const Color(0xFF3B1B1B) : const Color(0xFFFBE6E6),
      onErrorContainer: isDark ? const Color(0xFFFFD6D2) : const Color(0xFF7A1D1D),
      surface: c.bg,
      onSurface: c.text,
      onSurfaceVariant: c.text2,
      surfaceContainerLowest: c.surface,
      surfaceContainerLow: c.surface,
      surfaceContainer: c.surface2,
      surfaceContainerHigh: c.surface2,
      surfaceContainerHighest: c.line,
      outline: c.text3,
      outlineVariant: c.line,
      inverseSurface: isDark ? const Color(0xFFECEEF2) : const Color(0xFF22252B),
      onInverseSurface: isDark ? const Color(0xFF15171B) : const Color(0xFFF1F2F4),
      inversePrimary: inversePrimary,
      shadow: Colors.black,
      scrim: Colors.black,
      surfaceTint: Colors.transparent,
    );

    final control = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radii.control),
    );

    return ThemeData(
      useMaterial3: true,
      // Tighter on a computer, where a pointer is finer than a finger.
      visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
      textTheme: text,
      scaffoldBackgroundColor: c.bg,
      canvasColor: c.bg,
      splashFactory: InkRipple.splashFactory,
      extensions: [c, radii],
      iconTheme: IconThemeData(color: c.text2, size: 24),
      appBarTheme: AppBarTheme(
        backgroundColor: c.bg,
        foregroundColor: c.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: Space.gutter,
        titleTextStyle: text.titleLarge,
        iconTheme: IconThemeData(color: c.text),
        actionsIconTheme: IconThemeData(color: c.text2),
        systemOverlayStyle: (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
            .copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: c.surface,
            ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 64,
        indicatorColor: c.accentSoft,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radii.control),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? c.accent : c.text2,
            size: 24,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelSmall?.copyWith(
            color: states.contains(WidgetState.selected) ? c.text : c.text2,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: c.surface,
        indicatorColor: c.accentSoft,
        selectedIconTheme: IconThemeData(color: c.accent),
        unselectedIconTheme: IconThemeData(color: c.text2),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radii.card)),
        clipBehavior: Clip.antiAlias,
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: Space.gutter),
        minVerticalPadding: Space.m,
        horizontalTitleGap: Space.l,
        iconColor: c.text2,
        titleTextStyle: text.titleSmall,
        subtitleTextStyle: text.bodySmall,
      ),
      dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface2,
        hintStyle: text.bodyLarge?.copyWith(color: c.text3),
        labelStyle: text.bodyMedium,
        floatingLabelStyle: text.bodySmall?.copyWith(color: c.accent),
        helperStyle: text.bodySmall,
        contentPadding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radii.control),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radii.control),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radii.control),
          borderSide: BorderSide(color: c.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radii.control),
          borderSide: BorderSide(color: c.danger, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radii.control),
          borderSide: BorderSide(color: c.danger, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: control,
          textStyle: text.labelLarge,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: control,
          foregroundColor: c.text,
          side: BorderSide(color: c.line),
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 44),
          shape: control,
          foregroundColor: c.accent,
          textStyle: text.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: c.text2),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.accent,
        foregroundColor: scheme.onPrimary,
        elevation: 2,
        focusElevation: 2,
        hoverElevation: 3,
        highlightElevation: 3,
        extendedTextStyle: text.labelLarge,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radii.card)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: c.line,
        dragHandleSize: const Size(36, 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radii.sheet)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: text.titleMedium,
        contentTextStyle: text.bodyMedium,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radii.sheet)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        // On a computer a snack is a note at the foot of the window, as
        // wide as it reads well, rather than a bar across the sidebar.
        width: AppPlatform.isDesktop ? 520 : null,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: text.bodyMedium?.copyWith(color: scheme.onInverseSurface),
        actionTextColor: scheme.inversePrimary,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radii.control)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.bg,
        selectedColor: c.accentSoft,
        side: BorderSide(color: c.line),
        labelStyle: text.bodyMedium?.copyWith(color: c.text),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radii.control)),
        padding: const EdgeInsets.symmetric(horizontal: Space.s),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: c.accentSoft,
          selectedForegroundColor: c.text,
          foregroundColor: c.text2,
          side: BorderSide(color: c.line),
          shape: control,
          textStyle: text.labelMedium,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.accent,
        linearTrackColor: c.surface2,
        linearMinHeight: 4,
        circularTrackColor: c.surface2,
      ),
      switchTheme: SwitchThemeData(
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? Colors.transparent : c.line,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        side: BorderSide(color: c.text3, width: 1.5),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        textStyle: text.bodyLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radii.control),
          side: BorderSide(color: c.line),
        ),
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: c.accent,
        textColor: scheme.onPrimary,
        textStyle: text.labelSmall?.copyWith(fontFeatures: tabularFigures),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(6),
        ),
        textStyle: text.bodySmall?.copyWith(color: scheme.onInverseSurface),
      ),
      // On a computer a page changes at once beside a sidebar that stays
      // where it is, as desktop apps' pages do.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: _InstantPageTransitionsBuilder(),
          TargetPlatform.windows: _InstantPageTransitionsBuilder(),
          TargetPlatform.linux: _InstantPageTransitionsBuilder(),
        },
      ),
    );
  }
}

/// No transition: the new page is simply there.
class _InstantPageTransitionsBuilder extends PageTransitionsBuilder {
  const _InstantPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
