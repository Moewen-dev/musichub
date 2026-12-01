import 'package:flutter/widgets.dart';

import '../core/db/app_database.dart';

/// Sprache der Oberfläche: `null` folgt dem System, sonst fest gewählt.
/// Gespeichert in der Datenbank (`ui.language`), damit die Wahl einen
/// Neustart übersteht.
class LanguageSetting extends ValueNotifier<Locale?> {
  LanguageSetting(this._db) : super(_read(_db));

  static const key = 'ui.language';
  static const supported = [Locale('de'), Locale('en')];

  final AppDatabase _db;

  static Locale? _read(AppDatabase db) {
    final code = db.getMeta(key);
    return supported.where((l) => l.languageCode == code).firstOrNull;
  }

  void set(Locale? locale) {
    _db.setMeta(key, locale?.languageCode ?? 'system');
    value = locale;
  }

  /// Systemsprache auflösen: Englisch nur, wenn das System Englisch
  /// bevorzugt; alles andere bekommt Deutsch (Standardsprache der App).
  static Locale resolve(List<Locale>? system) {
    for (final l in system ?? const <Locale>[]) {
      if (l.languageCode == 'de') return const Locale('de');
      if (l.languageCode == 'en') return const Locale('en');
    }
    return const Locale('de');
  }
}
