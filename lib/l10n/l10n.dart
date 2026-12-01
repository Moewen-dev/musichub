import 'package:flutter/widgets.dart';

import 'app_localizations.dart';

export 'app_localizations.dart';

extension L10nContext on BuildContext {
  /// Texte in der aktuellen Sprache der Oberfläche.
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// Texte für Code ohne [BuildContext] (Importer, Jobs, Fehlermeldungen).
///
/// `MusicHubApp` setzt [current] auf die Sprache der Oberfläche; ohne App
/// (Unit-Tests, Hintergrund-Isolates) gilt Deutsch, die Standardsprache.
abstract final class L10n {
  static AppLocalizations current = lookupAppLocalizations(const Locale('de'));
}
