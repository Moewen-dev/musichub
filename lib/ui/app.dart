import 'package:material_ui/material_ui.dart';

import '../app/app_services.dart';
import 'screens/secret_gate.dart';
import 'shell.dart';
import 'theme.dart';

class MusicHubApp extends StatelessWidget {
  const MusicHubApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    final theme = buildHubTheme();
    return MaterialApp(
      title: 'MusicHub',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      theme: theme,
      darkTheme: theme,
      home: SecretGate(services: services, child: AppShell(services: services)),
    );
  }
}
