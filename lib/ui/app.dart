import 'package:material_ui/material_ui.dart';

import '../app/app_services.dart';
import '../app/language_setting.dart';
import '../l10n/l10n.dart';
import 'screens/secret_gate.dart';
import 'shell.dart';
import 'theme.dart';

class MusicHubApp extends StatelessWidget {
  const MusicHubApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    final theme = buildHubTheme();
    return ValueListenableBuilder<Locale?>(
      valueListenable: services.language,
      builder: (context, locale, _) => MaterialApp(
        onGenerateTitle: (context) => context.l10n.appTitle,
        debugShowCheckedModeBanner: false,
        themeMode: ThemeMode.dark,
        theme: theme,
        darkTheme: theme,
        locale: locale,
        supportedLocales: LanguageSetting.supported,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        localeListResolutionCallback: (system, _) => LanguageSetting.resolve(system),
        // Sprache für Code ohne BuildContext (L10n.current) mitführen.
        builder: (context, child) {
          L10n.current = context.l10n;
          return child!;
        },
        home: SecretGate(services: services, child: AppShell(services: services)),
      ),
    );
  }
}
