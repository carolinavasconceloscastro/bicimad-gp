import 'package:flutter/material.dart';

/// Azul de marca de BiciMAD. Se usa en superficies de marca (cabeceras,
/// degradados) donde el texto va en blanco.
const bicimadSocialBlue = Color(0xFF0071CD);
const bicimadArcadeYellow = Color(0xFFFFD43B);
const bicimadArcadeRed = Color(0xFFFF3B30);

/// Roboto es la fuente del sistema en Android; se nombra explícitamente en
/// los estilos de botón para que no dependan del estilo heredado.
const _fontFamily = 'Roboto';

/// Paleta oscura "premium". El fondo casi negro y las superficies elevadas
/// en escalones sutiles dan profundidad sin bordes, al estilo de las apps de
/// música; el azul se aclara para que sea legible sobre negro y el amarillo
/// arcade queda como acento para lo más importante.
abstract final class AppPalette {
  static const background = Color(0xFF0B0E13);
  static const surface = Color(0xFF151A21);
  static const surfaceHigh = Color(0xFF1D242D);
  static const surfaceHighest = Color(0xFF262E39);
  static const outline = Color(0xFF2C3540);
  static const outlineStrong = Color(0xFF44505E);
  static const text = Color(0xFFF3F6F9);
  static const textMuted = Color(0xFF9BA7B4);
  static const primary = Color(0xFF3D9BFF);
  static const onPrimary = Color(0xFF04121F);
  static const brandDeep = Color(0xFF00428A);
  static const success = Color(0xFF2FD27A);
  static const danger = Color(0xFFFF5C6C);

  // Pastillas de estado sobre fondo oscuro: fondo tintado, texto claro.
  static const tealSurface = Color(0x262DD4BF);
  static const tealText = Color(0xFF7CEBD8);
  static const tealBorder = Color(0x592DD4BF);
  static const dangerSurface = Color(0x29FF5C6C);
  static const dangerText = Color(0xFFFF9AA4);
  static const dangerBorder = Color(0x66FF5C6C);

  /// Degradado de marca para cabeceras: azul BiciMAD que se funde con el
  /// fondo, como la portada de un álbum.
  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1484F0), bicimadSocialBlue, brandDeep],
    stops: [0, 0.45, 1],
  );

  /// Brillo superior que se funde con el fondo en las pantallas de bienvenida.
  static const backdropGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF0D3A6B), Color(0xFF0B1A2C), background],
    stops: [0, 0.38, 0.8],
  );
}

ThemeData buildAppTheme() {
  final colorScheme =
      ColorScheme.fromSeed(
        seedColor: bicimadSocialBlue,
        brightness: Brightness.dark,
      ).copyWith(
        primary: AppPalette.primary,
        onPrimary: AppPalette.onPrimary,
        primaryContainer: const Color(0xFF0B3C6E),
        onPrimaryContainer: const Color(0xFFD5E8FF),
        secondary: bicimadArcadeYellow,
        onSecondary: const Color(0xFF241B00),
        secondaryContainer: const Color(0xFF3A3000),
        onSecondaryContainer: const Color(0xFFFFE89A),
        tertiary: AppPalette.success,
        error: AppPalette.danger,
        onError: const Color(0xFF2A0006),
        surface: AppPalette.surface,
        onSurface: AppPalette.text,
        onSurfaceVariant: AppPalette.textMuted,
        surfaceContainerLowest: AppPalette.background,
        surfaceContainerLow: const Color(0xFF11151B),
        surfaceContainer: AppPalette.surface,
        surfaceContainerHigh: AppPalette.surfaceHigh,
        surfaceContainerHighest: AppPalette.surfaceHighest,
        outline: AppPalette.outlineStrong,
        outlineVariant: AppPalette.outline,
        shadow: Colors.black,
        inverseSurface: AppPalette.text,
        onInverseSurface: AppPalette.background,
      );

  final baseText = Typography.material2021(
    platform: TargetPlatform.android,
  ).white.apply(bodyColor: AppPalette.text, displayColor: AppPalette.text);
  // Titulares compactos y en negrita, con el tracking cerrado que da el
  // aspecto editorial; el cuerpo se queda igual para no romper layouts.
  final textTheme = baseText.copyWith(
    displaySmall: baseText.displaySmall?.copyWith(
      fontWeight: FontWeight.w900,
      letterSpacing: -1.2,
    ),
    headlineLarge: baseText.headlineLarge?.copyWith(
      fontWeight: FontWeight.w900,
      letterSpacing: -1,
    ),
    headlineMedium: baseText.headlineMedium?.copyWith(
      fontWeight: FontWeight.w900,
      letterSpacing: -0.8,
    ),
    headlineSmall: baseText.headlineSmall?.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -0.5,
    ),
    titleLarge: baseText.titleLarge?.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -0.4,
    ),
    titleMedium: baseText.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    labelLarge: baseText.labelLarge?.copyWith(fontWeight: FontWeight.w700),
  );

  final pill = RoundedRectangleBorder(borderRadius: BorderRadius.circular(999));

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppPalette.background,
    canvasColor: AppPalette.background,
    textTheme: textTheme,
    splashFactory: InkSparkle.splashFactory,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: AppPalette.background,
      foregroundColor: AppPalette.text,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      titleTextStyle: textTheme.titleLarge?.copyWith(
        fontSize: 24,
        fontWeight: FontWeight.w900,
        letterSpacing: -0.6,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: AppPalette.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0x14FFFFFF)),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppPalette.outline,
      thickness: 1,
      space: 1,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppPalette.primary,
        foregroundColor: AppPalette.onPrimary,
        disabledBackgroundColor: AppPalette.surfaceHighest,
        disabledForegroundColor: AppPalette.textMuted,
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        textStyle: const TextStyle(
          fontFamily: _fontFamily,
          fontWeight: FontWeight.w800,
          fontSize: 15,
          letterSpacing: 0.2,
        ),
        shape: pill,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppPalette.text,
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        side: const BorderSide(color: AppPalette.outlineStrong, width: 1.2),
        textStyle: const TextStyle(
          fontFamily: _fontFamily,
          fontWeight: FontWeight.w800,
          fontSize: 15,
        ),
        shape: pill,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppPalette.primary,
        textStyle: const TextStyle(
          fontFamily: _fontFamily,
          fontWeight: FontWeight.w700,
        ),
        shape: pill,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStatePropertyAll(pill),
        side: const WidgetStatePropertyAll(
          BorderSide(color: AppPalette.outline),
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppPalette.text
              : AppPalette.surface,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppPalette.background
              : AppPalette.text,
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 8),
        ),
        visualDensity: VisualDensity.compact,
        textStyle: const WidgetStatePropertyAll(
          TextStyle(
            fontFamily: _fontFamily,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppPalette.surfaceHigh,
      selectedColor: AppPalette.text,
      side: BorderSide.none,
      shape: pill,
      labelStyle: const TextStyle(
        color: AppPalette.text,
        fontWeight: FontWeight.w700,
      ),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: AppPalette.text,
      unselectedLabelColor: AppPalette.textMuted,
      indicatorColor: AppPalette.primary,
      dividerColor: AppPalette.outline,
      labelStyle: TextStyle(fontWeight: FontWeight.w800),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppPalette.onPrimary
            : AppPalette.textMuted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppPalette.primary
            : AppPalette.surfaceHighest,
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppPalette.primary,
      linearTrackColor: AppPalette.surfaceHighest,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppPalette.surfaceHigh,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppPalette.surfaceHigh,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppPalette.text,
      contentTextStyle: const TextStyle(
        color: AppPalette.background,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    listTileTheme: const ListTileThemeData(iconColor: AppPalette.textMuted),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xF20B0E13),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 68,
      indicatorColor: AppPalette.primary.withValues(alpha: 0.18),
      indicatorShape: pill,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          color: selected ? AppPalette.text : AppPalette.textMuted,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          fontSize: 11,
          letterSpacing: 0.1,
          overflow: TextOverflow.ellipsis,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? AppPalette.primary : AppPalette.textMuted,
          size: 24,
        );
      }),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppPalette.surfaceHigh,
      prefixIconColor: AppPalette.textMuted,
      labelStyle: const TextStyle(color: AppPalette.textMuted),
      floatingLabelStyle: const TextStyle(
        color: AppPalette.primary,
        fontWeight: FontWeight.w700,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0x14FFFFFF)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppPalette.primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppPalette.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppPalette.danger, width: 2),
      ),
    ),
  );
}
