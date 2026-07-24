import 'package:flutter/material.dart';

// Spotify-like neutral palette.
const _bg = Color(0xFF121212); // base background
const _surface = Color(0xFF181818); // cards / elevated
const _surfaceHigh = Color(0xFF242424); // higher elevation
const _surfaceHighest = Color(0xFF2A2A2A);
const _muted = Color(0xFFB3B3B3); // secondary text/icons

// Light neutrals.
const _bgLight = Color(0xFFFAFAFA);
const _surfaceLight = Color(0xFFFFFFFF);

/// Black or white, whichever reads better on [c] — used for text/icons on the
/// vivid accent (Spotify green buttons carry black glyphs).
Color onAccent(Color c) =>
    c.computeLuminance() > 0.5 ? Colors.black : Colors.white;

ThemeData buildTheme({required bool isDark, required Color accent}) {
  final brightness = isDark ? Brightness.dark : Brightness.light;
  var scheme = ColorScheme.fromSeed(seedColor: accent, brightness: brightness);

  // Keep the neutral shell Spotify-flat, but make the accent itself vivid
  // rather than the muted tone fromSeed would pick.
  scheme = scheme.copyWith(
    primary: accent,
    onPrimary: onAccent(accent),
  );

  if (isDark) {
    scheme = scheme.copyWith(
      surface: _bg,
      onSurface: Colors.white,
      onSurfaceVariant: _muted,
      surfaceContainerLowest: _bg,
      surfaceContainerLow: _surface,
      surfaceContainer: _surface,
      surfaceContainerHigh: _surfaceHigh,
      surfaceContainerHighest: _surfaceHighest,
      outlineVariant: const Color(0xFF2A2A2A),
    );
  } else {
    scheme = scheme.copyWith(
      surface: _bgLight,
      surfaceContainerLowest: _bgLight,
      surfaceContainerLow: _surfaceLight,
      surfaceContainer: _surfaceLight,
      surfaceContainerHigh: const Color(0xFFF0F0F0),
      surfaceContainerHighest: const Color(0xFFE8E8E8),
    );
  }

  final scaffoldBg = isDark ? _bg : _bgLight;

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scaffoldBg,
    splashFactory: InkSparkle.splashFactory,
    fontFamily: null,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      foregroundColor: scheme.onSurface,
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: scheme.onSurface,
      unselectedLabelColor: scheme.onSurfaceVariant,
      indicatorColor: scheme.primary,
      dividerColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainer,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    sliderTheme: SliderThemeData(
      trackHeight: 4,
      activeTrackColor: scheme.onSurface,
      inactiveTrackColor: scheme.onSurface.withValues(alpha: 0.20),
      thumbColor: scheme.onSurface,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
    ),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 16),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      elevation: 2,
      extendedTextStyle:
          const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.onSurface.withValues(alpha: 0.06),
      space: 1,
      thickness: 1,
    ),
  );
}
