import 'dart:async';
import 'dart:io';

import '../core/net/api_client.dart';
import '../core/net/oauth.dart';
import '../services/lastfm/lastfm_api.dart';
import '../services/spotify/spotify_export_importer.dart';

/// Übersetzt technische Fehler in Hinweise, mit denen auch Laien etwas
/// anfangen können (Pflichtenheft Kap. 3.1, Punkt 4). [service] ist der
/// Anzeigename des Dienstes, falls bekannt („Spotify“, „Tidal“).
String friendlyError(Object error, {String? service}) {
  final name = service ?? 'Der Dienst';
  final e = error;
  if (e is LastfmException) return e.userMessage;
  if (e is SpotifyExportException) return e.message;
  if (e is ArgumentError && e.message is String) return e.message as String;

  if (e is OAuthException) {
    final code = e.code ?? '';
    final text = e.message.toLowerCase();
    if (code == 'cancelled') return 'Anmeldung abgebrochen.';
    if (code == 'access_denied') {
      return 'Du hast den Zugriff im Browser abgelehnt. Starte die Anmeldung neu und klicke dort auf „Zustimmen“.';
    }
    if (code == 'not_connected') return '$name ist nicht verbunden. Bitte zuerst anmelden.';
    if (code == 'invalid_client' || text.contains('invalid client')) {
      return 'Die Client-ID wird nicht erkannt. Kopiere sie noch einmal aus dem Entwicklerportal (ohne Leerzeichen).';
    }
    if (text.contains('redirect')) {
      return 'Die Redirect-URI stimmt nicht überein. Trage sie im Entwicklerportal genau so ein, wie MusicHub sie anzeigt, '
          'und speichere die App-Einstellungen dort.';
    }
    if (code == 'invalid_grant') {
      return 'Die Anmeldung ist abgelaufen oder wurde widerrufen. Bitte erneut verbinden.';
    }
    if (text.contains('zeitüberschreitung')) {
      return 'Vom Browser kam keine Rückmeldung. Meist stimmt die Redirect-URI oder die Client-ID nicht. '
          'Sieh im Browserfenster nach, ob dort eine Fehlermeldung steht.';
    }
    if (text.contains('state')) {
      return 'Die Anmeldung kam aus einem veralteten Browserfenster. Schließe es und starte die Anmeldung neu.';
    }
    if (text.contains('refresh-token')) return '$name: Bitte erneut anmelden.';
    return 'Anmeldung fehlgeschlagen: ${e.message}';
  }

  if (e is ApiException) {
    return switch (e.statusCode) {
      401 => '$name hat die Anmeldung nicht akzeptiert. Bitte in den Einstellungen trennen und neu verbinden.',
      403 when service == 'Spotify' =>
        'Spotify verweigert den Zugriff. Dein Spotify-Konto muss in der Entwickler-App unter „User Management“ '
            'eingetragen sein, und der App-Besitzer braucht Spotify Premium.',
      403 => '$name verweigert den Zugriff. Prüfe im Entwicklerportal, ob alle nötigen Berechtigungen (Scopes) '
          'aktiviert sind, und verbinde dich danach neu.',
      404 => '$name kennt den angefragten Eintrag nicht (mehr).',
      429 => '$name meldet zu viele Anfragen. Bitte in ein paar Minuten noch einmal versuchen.',
      >= 500 => '$name ist gerade gestört. Bitte später noch einmal versuchen.',
      _ => '$name antwortet mit einem Fehler (HTTP ${e.statusCode}).',
    };
  }

  if (e is SocketException) {
    final os = e.osError?.errorCode;
    // 10048 (Windows) / 98 (Linux): Port belegt.
    if (os == 10048 || os == 98 || e.message.contains('bind')) {
      return 'Der Anmelde-Port ist belegt. Läuft MusicHub zweimal oder eine Anmeldung noch im Hintergrund? '
          'Warte kurz oder starte MusicHub neu.';
    }
    return 'Keine Verbindung zum Internet oder zum Dienst. Prüfe deine Internetverbindung.';
  }
  if (e is HandshakeException || e is TlsException) {
    return 'Die sichere Verbindung ist fehlgeschlagen. Stimmen Datum und Uhrzeit des Computers?';
  }
  if (e is TimeoutException) return '$name antwortet nicht. Bitte später noch einmal versuchen.';
  if (e is HttpException) return 'Keine Verbindung zum Dienst: ${e.message}';
  if (e is StateError) return e.message;
  return 'Unerwarteter Fehler: $e';
}

/// Anzeigename zu einer Dienst-ID.
String? serviceLabel(String? id) => switch (id) {
      'spotify' => 'Spotify',
      'tidal' => 'Tidal',
      'lastfm' => 'Last.fm',
      _ => null,
    };

/// Wie [friendlyError], leitet den Dienst aus dem Job-Typ ab
/// (`spotify.import` → Spotify).
String friendlyJobError(Object error, String jobType) =>
    friendlyError(error, service: serviceLabel(jobType.split('.').first));
