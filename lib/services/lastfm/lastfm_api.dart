import 'dart:convert';

import '../../core/history/history_store.dart';
import '../../core/net/api_client.dart';

class LastfmConfig {
  static const service = 'lastfm';
  static final apiBase = Uri.parse('https://ws.audioscrobbler.com/2.0/');
  static final createKeyUrl = Uri.parse('https://www.last.fm/api/account/create');
  static final website = Uri.parse('https://www.last.fm');

  /// Ein Last.fm-API-Key besteht aus 32 Hex-Zeichen.
  static bool isValidApiKey(String key) => RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(key.trim());

  static bool isValidUser(String user) => RegExp(r'^[A-Za-z][\w-]{1,14}$').hasMatch(user.trim());
}

/// Fehler laut Last.fm (`{"error": 17, "message": "..."}`).
class LastfmException implements Exception {
  LastfmException(this.code, this.message);

  final int code;
  final String message;

  static const invalidApiKey = 10;
  static const notFound = 6;
  static const loginRequired = 17;
  static const rateLimit = 29;

  /// Vorübergehend: Dienst überlastet, Backend-Fehler, Rate-Limit.
  bool get isTemporary => code == 8 || code == 11 || code == 16 || code == rateLimit;

  /// Verständliche Meldung für die Oberfläche.
  String get userMessage => switch (code) {
        invalidApiKey || 26 => 'Der API-Key ist ungültig oder gesperrt.',
        notFound => 'Diesen Last.fm-Nutzer gibt es nicht.',
        loginRequired => 'Das Last.fm-Profil verbirgt die Hörhistorie. In Last.fm unter '
            'Einstellungen → Datenschutz „Hörhistorie verbergen“ ausschalten und erneut versuchen.',
        rateLimit => 'Last.fm bremst gerade (zu viele Anfragen). Bitte später erneut versuchen.',
        _ => 'Last.fm meldet: $message',
      };

  @override
  String toString() => 'LastfmException($code): $message';
}

class LastfmUser {
  const LastfmUser({required this.name, required this.playcount, this.registered});
  final String name;
  final int playcount;
  final DateTime? registered;
}

class LastfmPage {
  const LastfmPage({required this.tracks, required this.page, required this.totalPages, required this.total});
  final List<PlayRecord> tracks;
  final int page;
  final int totalPages;
  final int total;
}

/// Lesender Zugriff auf die Last.fm-API (nur API-Key, keine Anmeldung).
///
/// Höchstens eine Anfrage je [minInterval] (Pflichtenheft 3.3a: ~2/s).
/// Vorübergehende Fehler (u. a. 29 „Rate limit exceeded“) werden mit
/// wachsender Pause wiederholt.
class LastfmApi {
  LastfmApi(
    this._client,
    this.apiKey, {
    this.minInterval = const Duration(milliseconds: 500),
    this.maxRetries = 4,
    Future<void> Function(Duration)? sleep,
    DateTime Function()? now,
  })  : _sleep = sleep ?? Future.delayed,
        _now = now ?? DateTime.now;

  final ApiClient _client;
  final String apiKey;
  final Duration minInterval;
  final int maxRetries;
  final Future<void> Function(Duration) _sleep;
  final DateTime Function() _now;
  DateTime? _last;

  Future<Map<String, Object?>> _call(String method, Map<String, String> params) async {
    for (var attempt = 1;; attempt++) {
      final last = _last;
      if (last != null) {
        final wait = minInterval - _now().difference(last);
        if (wait > Duration.zero) await _sleep(wait);
      }
      _last = _now();
      try {
        final json = await _client.getJson('', query: {
          ...params,
          'method': method,
          'api_key': apiKey,
          'format': 'json',
        });
        final map = (json as Map?)?.cast<String, Object?>() ?? const {};
        if (map['error'] != null) throw _error(map);
        return map;
      } on ApiException catch (e) {
        final err = _parseError(e.body);
        if (err == null) rethrow;
        if (!err.isTemporary || attempt > maxRetries) throw err;
        await _sleep(Duration(seconds: 2 << attempt));
      } on LastfmException catch (e) {
        if (!e.isTemporary || attempt > maxRetries) rethrow;
        await _sleep(Duration(seconds: 2 << attempt));
      }
    }
  }

  static LastfmException _error(Map<String, Object?> map) =>
      LastfmException((map['error'] as num).toInt(), map['message'] as String? ?? '');

  static LastfmException? _parseError(String body) {
    try {
      final map = (jsonDecode(body) as Map).cast<String, Object?>();
      return map['error'] is num ? _error(map) : null;
    } on Object {
      return null;
    }
  }

  Future<LastfmUser> userInfo(String user) async {
    final u = ((await _call('user.getinfo', {'user': user}))['user'] as Map).cast<String, Object?>();
    final registered = int.tryParse('${(u['registered'] as Map?)?['unixtime'] ?? ''}');
    return LastfmUser(
      name: u['name'] as String? ?? user,
      playcount: int.tryParse('${u['playcount']}') ?? 0,
      registered: registered == null ? null : DateTime.fromMillisecondsSinceEpoch(registered * 1000, isUtc: true),
    );
  }

  /// Scrobbles, neueste zuerst. [from]/[to] in ganzen Sekunden, inklusive.
  Future<LastfmPage> recentTracks(String user, {int page = 1, int limit = 200, DateTime? from, DateTime? to}) async {
    final json = await _call('user.getrecenttracks', {
      'user': user,
      'limit': '$limit',
      'page': '$page',
      if (from != null) 'from': '${from.millisecondsSinceEpoch ~/ 1000}',
      if (to != null) 'to': '${to.millisecondsSinceEpoch ~/ 1000}',
    });
    final rt = (json['recenttracks'] as Map?)?.cast<String, Object?>() ?? const {};
    final attr = (rt['@attr'] as Map?)?.cast<String, Object?>() ?? const {};
    final raw = rt['track'];
    // Bei genau einem Eintrag liefert Last.fm ein Objekt statt einer Liste.
    final list = raw is List ? raw : (raw is Map ? [raw] : const []);
    final tracks = <PlayRecord>[];
    for (final t in list) {
      final m = (t as Map).cast<String, Object?>();
      if ((m['@attr'] as Map?)?['nowplaying'] == 'true') continue;
      final uts = int.tryParse('${(m['date'] as Map?)?['uts'] ?? ''}');
      final title = m['name'] as String?;
      final artist = _text(m['artist']);
      if (uts == null || title == null || title.isEmpty || artist == null) continue;
      tracks.add(PlayRecord(
        ts: DateTime.fromMillisecondsSinceEpoch(uts * 1000, isUtc: true),
        msPlayed: 0,
        title: title,
        artist: artist,
        album: _text(m['album']),
      ));
    }
    return LastfmPage(
      tracks: tracks,
      page: int.tryParse('${attr['page']}') ?? page,
      totalPages: int.tryParse('${attr['totalPages']}') ?? 0,
      total: int.tryParse('${attr['total']}') ?? 0,
    );
  }

  /// Dauer laut Last.fm, `null` wenn unbekannt.
  Future<int?> trackDurationMs(String artist, String title) async {
    try {
      final json = await _call('track.getinfo', {'artist': artist, 'track': title, 'autocorrect': '1'});
      final ms = int.tryParse('${(json['track'] as Map?)?['duration'] ?? ''}');
      return ms == null || ms <= 0 ? null : ms;
    } on LastfmException catch (e) {
      if (e.code == LastfmException.notFound) return null;
      rethrow;
    }
  }

  static String? _text(Object? v) {
    final s = v is Map ? (v['#text'] ?? v['name']) as String? : v as String?;
    return s == null || s.trim().isEmpty ? null : s;
  }
}
