import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wird von `flutter test` automatisch vor allen Tests geladen.
///
/// Die Testumgebung meldet sonst `en_US` als Systemsprache. Die UI-Tests
/// suchen nach deutschen Texten (Standardsprache der App), also gilt in den
/// Tests Deutsch, solange ein Test nichts anderes einstellt.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher.localesTestValue = const [Locale('de', 'DE')];
  await testMain();
}
