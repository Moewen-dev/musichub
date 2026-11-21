import 'dart:async';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import 'app/app_services.dart';
import 'ui/app.dart';

/// Standard-Einstieg (Version für Freunde & Familie, ohne YouTube-Quelle).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final services = await AppServices.initialize();

  // Unbehandelte Fehler ins Protokoll schreiben statt sie zu verlieren.
  FlutterError.onError = (details) {
    services.logger.error('flutter', details.exceptionAsString(), details.exception, details.stack);
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    services.logger.error('app', 'Unbehandelter Fehler', error, stack);
    return true;
  };

  runApp(MusicHubApp(services: services));
}
