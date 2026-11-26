/// Versionsnummer der App. Das Build-Skript setzt sie aus `pubspec.yaml`
/// (`--dart-define=MUSICHUB_VERSION=…`), siehe `tool/release_windows.ps1`.
const appVersion = String.fromEnvironment('MUSICHUB_VERSION', defaultValue: '0.1.0');

/// Adresse der `latest.json` auf dem vServer. Leer: keine Update-Prüfung
/// (z. B. bei Entwickler-Builds). Gesetzt per
/// `--dart-define=MUSICHUB_UPDATE_URL=https://…/latest.json`.
const updateUrl = String.fromEnvironment('MUSICHUB_UPDATE_URL');
