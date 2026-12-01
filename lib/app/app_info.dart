import 'package:flutter/foundation.dart';

/// Versionsnummer der App. Das Build-Skript setzt sie aus `pubspec.yaml`
/// (`--dart-define=MUSICHUB_VERSION=…`), siehe `tool/release_windows.ps1`.
const appVersion = String.fromEnvironment('MUSICHUB_VERSION', defaultValue: '0.1.0');

/// `latest.json` des neuesten GitHub-Releases. GitHub leitet `latest/download`
/// auf das jüngste Release (ohne Vorabversionen) weiter; die Release-Pipeline
/// hängt die Datei an jedes Release.
const githubLatestJson = 'https://github.com/Moewen-dev/musichub/releases/latest/download/latest.json';

/// Adresse der Update-Prüfung. Release-Builds fragen standardmäßig GitHub,
/// Debug-Builds (`flutter run`) gar nicht. Beides lässt sich mit
/// `--dart-define=MUSICHUB_UPDATE_URL=…` überschreiben, ein leerer Wert
/// schaltet die Prüfung ab.
const updateUrl = kReleaseMode
    ? String.fromEnvironment('MUSICHUB_UPDATE_URL', defaultValue: githubLatestJson)
    : String.fromEnvironment('MUSICHUB_UPDATE_URL');
