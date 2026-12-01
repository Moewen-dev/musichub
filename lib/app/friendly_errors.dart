import 'dart:async';
import 'dart:io';

import '../core/net/api_client.dart';
import '../core/net/oauth.dart';
import '../services/lastfm/lastfm_api.dart';
import '../services/spotify/spotify_export_importer.dart';
import '../l10n/l10n.dart';

/// Übersetzt technische Fehler in Hinweise, mit denen auch Laien etwas
/// anfangen können (Pflichtenheft Kap. 3.1, Punkt 4). [service] ist der
/// Anzeigename des Dienstes, falls bekannt („Spotify“, „Tidal“).
String friendlyError(Object error, {String? service}) {
  final l = L10n.current;
  final name = service ?? l.errServiceGeneric;
  final e = error;
  if (e is LastfmException) return e.userMessage;
  if (e is SpotifyExportException) return e.message;
  if (e is ArgumentError && e.message is String) return e.message as String;

  if (e is OAuthException) {
    final code = e.code ?? '';
    final text = e.message.toLowerCase();
    if (code == 'cancelled') return l.errLoginCancelled;
    if (code == 'access_denied') {
      return l.errAccessDenied;
    }
    if (code == 'not_connected') return l.errNotConnected(name);
    if (code == 'invalid_client' || text.contains('invalid client')) {
      return l.errInvalidClient;
    }
    if (text.contains('redirect')) {
      return l.errRedirect;
    }
    if (code == 'invalid_grant') {
      return l.errInvalidGrant;
    }
    if (text.contains('zeitüberschreitung')) {
      return l.errLoginTimeout;
    }
    if (text.contains('state')) {
      return l.errState;
    }
    if (text.contains('refresh-token')) return l.errSignInAgain(name);
    return l.errLoginFailed(e.message);
  }

  if (e is ApiException) {
    return switch (e.statusCode) {
      401 => l.err401(name),
      403 when service == 'Spotify' =>
        l.err403Spotify,
      403 => l.err403(name),
      404 => l.err404(name),
      429 => l.err429(name),
      >= 500 => l.err5xx(name),
      _ => l.errHttp(name, e.statusCode),
    };
  }

  if (e is SocketException) {
    final os = e.osError?.errorCode;
    // 10048 (Windows) / 98 (Linux): Port belegt.
    if (os == 10048 || os == 98 || e.message.contains('bind')) {
      return l.errPortInUse;
    }
    return l.errOffline;
  }
  if (e is HandshakeException || e is TlsException) {
    return l.errTls;
  }
  if (e is TimeoutException) return l.errTimeout(name);
  if (e is HttpException) return l.errHttpException(e.message);
  if (e is StateError) return e.message;
  return l.errUnexpected('$e');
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
