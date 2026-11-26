import 'package:material_ui/material_ui.dart';

/// Farb- und Schriftsystem von MusicHub.
///
/// Grundidee: ein gedämpfter, violett-dunkler „Hörraum“ mit warmem
/// Bernstein als Akzent (wie das Glimmen eines Röhrenverstärkers).
/// Grün und Türkis bleiben bewusst frei – sie gehören Spotify und Tidal,
/// damit Dienstfarben in der App nie mit „Aktion“ oder „Auswahl“
/// verwechselt werden.
abstract final class Hub {
  // Flächen, von hinten nach vorne.
  static const ink = Color(0xFF17151D);
  static const ink1 = Color(0xFF1E1B26);
  static const ink2 = Color(0xFF26222F);
  static const ink3 = Color(0xFF302B3A);
  static const ink4 = Color(0xFF3B3547);

  // Text.
  static const paper = Color(0xFFEDE8F2);
  static const haze = Color(0xFFA8A0B5);
  static const line = Color(0xFF3A3445);
  static const outlineMuted = Color(0xFF5C5468);

  // Akzent: Bernstein.
  static const amber = Color(0xFFF2A93B);
  static const amberDeep = Color(0xFF4A3410);
  static const onAmber = Color(0xFF2B1B00);

  // Zweitakzent für „unsicher / zu prüfen“: gedecktes Rosé.
  static const rose = Color(0xFFE58FA6);
  static const roseDeep = Color(0xFF4D2432);

  static const error = Color(0xFFFF7B6E);

  // Dienstfarben (nur für Dienste verwenden).
  static const spotify = Color(0xFF1DB954);
  static const tidal = Color(0xFF33D1D1);

  static Color service(String service) => switch (service) {
        'spotify' || 'spotify-export' => spotify,
        'tidal' => tidal,
        _ => haze,
      };

  /// Ziffern gleich breit, damit Dauern und Zahlen sauber untereinander stehen.
  static const tabular = [FontFeature.tabularFigures()];
}

ThemeData buildHubTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Hub.amber,
    onPrimary: Hub.onAmber,
    primaryContainer: Hub.amberDeep,
    onPrimaryContainer: Color(0xFFFFDDA8),
    secondary: Hub.haze,
    onSecondary: Hub.ink,
    secondaryContainer: Hub.ink3,
    onSecondaryContainer: Hub.paper,
    tertiary: Hub.rose,
    onTertiary: Color(0xFF3A1020),
    tertiaryContainer: Hub.roseDeep,
    onTertiaryContainer: Color(0xFFFFD9E2),
    error: Hub.error,
    onError: Color(0xFF3B0904),
    errorContainer: Color(0xFF5C1A14),
    onErrorContainer: Color(0xFFFFDAD5),
    surface: Hub.ink,
    onSurface: Hub.paper,
    onSurfaceVariant: Hub.haze,
    surfaceContainerLowest: Color(0xFF131118),
    surfaceContainerLow: Hub.ink1,
    surfaceContainer: Hub.ink1,
    surfaceContainerHigh: Hub.ink2,
    surfaceContainerHighest: Hub.ink3,
    outline: Color(0xFF5C5468),
    outlineVariant: Hub.line,
    inverseSurface: Hub.paper,
    onInverseSurface: Hub.ink,
    inversePrimary: Color(0xFF7A5410),
    shadow: Colors.black,
    scrim: Colors.black,
    surfaceTint: Colors.transparent,
  );

  final base = ThemeData(colorScheme: scheme, useMaterial3: true, brightness: Brightness.dark);
  final t = base.textTheme;
  final text = t.copyWith(
    headlineSmall: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.4, fontSize: 26),
    titleLarge: t.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.2, fontSize: 20),
    titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    titleSmall: t.titleSmall?.copyWith(fontWeight: FontWeight.w600, color: Hub.haze),
    bodySmall: t.bodySmall?.copyWith(color: Hub.haze),
  ).apply(bodyColor: Hub.paper, displayColor: Hub.paper);

  final rounded12 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));

  return base.copyWith(
    scaffoldBackgroundColor: Hub.ink,
    canvasColor: Hub.ink,
    textTheme: text,
    dividerTheme: const DividerThemeData(color: Hub.line, thickness: 1, space: 1),
    cardTheme: CardThemeData(
      color: Hub.ink1,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Hub.line),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Hub.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: text.titleLarge,
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Hub.ink1,
      indicatorColor: Hub.amberDeep,
      selectedIconTheme: const IconThemeData(color: Hub.amber),
      unselectedIconTheme: const IconThemeData(color: Hub.haze),
      selectedLabelTextStyle: text.labelLarge?.copyWith(color: Hub.paper, fontWeight: FontWeight.w700),
      unselectedLabelTextStyle: text.labelLarge?.copyWith(color: Hub.haze, fontWeight: FontWeight.w500),
    ),
    navigationDrawerTheme: NavigationDrawerThemeData(
      backgroundColor: Hub.ink1,
      indicatorColor: Hub.amberDeep,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? Hub.amber : Hub.haze),
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: Hub.haze,
      selectedColor: Hub.paper,
      selectedTileColor: Hub.amberDeep.withValues(alpha: 0.55),
      shape: rounded12,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Hub.ink2,
      hintStyle: const TextStyle(color: Hub.haze),
      prefixIconColor: Hub.haze,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Hub.amber, width: 1.5),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      side: const BorderSide(color: Hub.outlineMuted, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: Hub.ink1,
      selectedColor: Hub.amberDeep,
      side: const BorderSide(color: Hub.line),
      shape: const StadiumBorder(),
      checkmarkColor: Hub.amber,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Hub.amberDeep : Hub.ink1,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? const Color(0xFFFFDDA8) : Hub.haze,
        ),
        side: const WidgetStatePropertyAll(BorderSide(color: Hub.line)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Hub.ink4,
      contentTextStyle: text.bodyMedium?.copyWith(color: Hub.paper),
      actionTextColor: Hub.amber,
      shape: rounded12,
      width: 520,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: Hub.ink4, borderRadius: BorderRadius.circular(8)),
      textStyle: text.bodySmall?.copyWith(color: Hub.paper),
      waitDuration: const Duration(milliseconds: 400),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Hub.ink2,
      surfaceTintColor: Colors.transparent,
      shape: rounded12,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Hub.ink1,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    bannerTheme: const MaterialBannerThemeData(backgroundColor: Hub.ink2),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: Hub.amber,
      linearTrackColor: Hub.ink3,
    ),
    badgeTheme: const BadgeThemeData(backgroundColor: Hub.rose, textColor: Color(0xFF3A1020)),
    expansionTileTheme: const ExpansionTileThemeData(
      shape: Border(),
      collapsedShape: Border(),
    ),
  );
}

/// Ab dieser Breite: Desktop-Layout mit Seitenleiste, darunter Menü und
/// App-Leiste (die dann schon den Titel der Seite zeigt).
const double kWideLayoutBreakpoint = 840;

bool isWideLayout(BuildContext context) => MediaQuery.sizeOf(context).width >= kWideLayoutBreakpoint;
