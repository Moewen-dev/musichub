import 'package:material_ui/material_ui.dart';

import '../app/app_services.dart';
import 'screens/secret_gate.dart';
import 'shell.dart';

class MusicHubApp extends StatelessWidget {
  const MusicHubApp({super.key, required this.services});

  final AppServices services;

  static const _seed = Color(0xFF3DDC97);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MusicHub',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: _seed),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _seed,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: SecretGate(services: services, child: AppShell(services: services)),
    );
  }
}
