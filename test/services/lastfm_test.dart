import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/app/lastfm_account.dart';
import 'package:musichub/core/db/app_database.dart';
import 'package:musichub/core/history/history_store.dart';
import 'package:musichub/core/jobs/job_queue.dart';
import 'package:musichub/core/net/api_client.dart';
import 'package:musichub/core/secrets/secret_store.dart';
import 'package:musichub/services/lastfm/lastfm_api.dart';
import 'package:musichub/services/lastfm/lastfm_importer.dart';

const _key = '0123456789abcdef0123456789abcdef';

/// Nachgebaute Last.fm-API: Scrobbles neueste zuerst, `from`/`to`/`page`.
class _FakeLastfm {
  _FakeLastfm(this.server) {
    server.listen((req) async {
      final q = req.uri.queryParameters;
      requests.add(q);
      req.response.headers.contentType = ContentType.json;
      Object body;
      if (q['api_key'] != _key) {
        req.response.statusCode = 403;
        body = {'error': 10, 'message': 'Invalid API key'};
      } else if (failNext != null) {
        req.response.statusCode = failNext!.$1;
        body = {'error': failNext!.$2, 'message': 'x'};
        failNext = null;
      } else {
        body = switch (q['method']) {
          'user.getinfo' => {
              'user': {'name': 'tom', 'playcount': '${scrobbles.length}', 'registered': {'unixtime': '1300000000'}},
            },
          'user.getrecenttracks' => hidden ? {'error': 17, 'message': 'Login: User required to be logged in'} : _recent(q),
          'track.getinfo' => q['track'] == 'Genesis' ? {'track': {'name': 'Genesis', 'duration': '234000'}} : {'error': 6, 'message': 'Track not found'},
          _ => {'error': 3, 'message': 'Invalid Method'},
        };
      }
      req.response.write(jsonEncode(body));
      await req.response.close();
    });
  }

  final HttpServer server;
  final requests = <Map<String, String>>[];

  /// (Sekunden, Künstler, Titel), beliebige Reihenfolge.
  var scrobbles = <(int, String, String)>[];
  var nowPlaying = true;
  var hidden = false;
  (int, int)? failNext;

  Map<String, Object?> _recent(Map<String, String> q) {
    final from = int.tryParse(q['from'] ?? '') ?? 0;
    final to = int.tryParse(q['to'] ?? '') ?? 1 << 40;
    final limit = int.parse(q['limit'] ?? '50');
    final page = int.parse(q['page'] ?? '1');
    final all = scrobbles.where((s) => s.$1 >= from && s.$1 <= to).toList()..sort((a, b) => b.$1.compareTo(a.$1));
    final slice = all.skip((page - 1) * limit).take(limit).toList();
    final tracks = [
      if (nowPlaying && page == 1)
        {'name': 'Läuft gerade', 'artist': {'#text': 'X'}, '@attr': {'nowplaying': 'true'}},
      for (final s in slice)
        {
          'name': s.$3,
          'artist': {'#text': s.$2, 'mbid': ''},
          'album': {'#text': s.$3 == 'Genesis' ? '†' : ''},
          'date': {'uts': '${s.$1}', '#text': ''},
        },
    ];
    return {
      'recenttracks': {
        // Ein einzelner Eintrag kommt als Objekt, nicht als Liste.
        'track': tracks.length == 1 ? tracks.single : tracks,
        '@attr': {
          'user': 'tom',
          'page': '$page',
          'perPage': '$limit',
          'totalPages': '${(all.length / limit).ceil()}',
          'total': '${all.length}',
        },
      },
    };
  }
}

void main() {
  late _FakeLastfm fake;
  late AppDatabase db;
  late LastfmAccount account;
  final sleeps = <Duration>[];

  setUp(() async {
    fake = _FakeLastfm(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));
    db = AppDatabase.inMemory();
    sleeps.clear();
    account = LastfmAccount(
      secrets: MemorySecretStore(),
      db: db,
      apiBase: Uri.parse('http://127.0.0.1:${fake.server.port}/2.0/'),
      apiOptions: (client, key) => LastfmApi(client, key, sleep: (d) async => sleeps.add(d)),
    );
  });
  tearDown(() async {
    db.close();
    await fake.server.close(force: true);
  });

  test('Verbinden prüft Key, Nutzer und lesbare Historie', () async {
    await expectLater(
      account.connect('tom', 'ffffffffffffffffffffffffffffffff'),
      throwsA(isA<LastfmException>().having((e) => e.userMessage, 'Meldung', contains('API-Key ist ungültig'))),
    );
    fake.hidden = true;
    await expectLater(
      account.connect('tom', _key),
      throwsA(isA<LastfmException>().having((e) => e.userMessage, 'Meldung', contains('Hörhistorie verbergen'))),
    );
    expect(account.isConfigured, isFalse);

    fake.hidden = false;
    final info = await account.connect(' tom ', _key);
    expect(info.playcount, 0);
    expect(account.isConfigured, isTrue);
    expect(account.user, 'tom');
    expect(fake.requests.first['format'], 'json');
  });

  test('Rate-Limit (Fehler 29): warten und erneut versuchen', () async {
    fake.failNext = (400, 29);
    final api = account.api(_key);
    expect((await api.userInfo('tom')).name, 'tom');
    expect(fake.requests, hasLength(2));
  });

  group('Import', () {
    late JobQueue queue;
    var now = DateTime.utc(2025, 6, 1);

    setUp(() async {
      await account.connect('tom', _key);
      queue = JobQueue(db)..start();
      queue.register(
        LastfmImporter.jobType,
        (ctx) => LastfmImporter(db: db, api: account.api(), user: 'tom', now: () => now).run(ctx),
      );
      queue.register(LastfmDurationJob.jobType, (ctx) => LastfmDurationJob(db: db, api: account.api()).run(ctx));
    });
    tearDown(() => queue.dispose());

    Future<void> run(String type) async {
      final id = queue.enqueue(type);
      await queue.idle();
      expect(queue.status(id)!.error, isNull);
      expect(queue.status(id)!.status, JobStatus.done);
    }

    test('alle Seiten, danach nur Neues; Dauer per track.getInfo', () async {
      final base = DateTime.utc(2025, 1, 1).millisecondsSinceEpoch ~/ 1000;
      fake.scrobbles = [for (var i = 0; i < 450; i++) (base + i * 300, 'Artist $i', 'Song ${i % 7}')];
      fake.scrobbles.add((base - 1000, 'Justice', 'Genesis'));
      fake.requests.clear();
      await run(LastfmImporter.jobType);

      final store = HistoryStore(db);
      expect(store.count(source: 'lastfm'), 451, reason: '„Läuft gerade“ übersprungen');
      final pages = fake.requests.where((r) => r['method'] == 'user.getrecenttracks').toList();
      expect(pages.map((r) => r['page']), ['1', '2', '3']);
      expect(pages.map((r) => r['limit']).toSet(), {'200'});
      expect(pages.first.containsKey('from'), isFalse);
      expect(sleeps, isNotEmpty, reason: 'Pause zwischen Anfragen');
      expect(db.raw.select("SELECT album FROM play_event WHERE title = 'Genesis'").first['album'], '†');

      // Zweiter Lauf: nur ab dem neuesten Scrobble.
      final newest = base + 449 * 300;
      fake.scrobbles.add((newest + 60, 'Neu', 'Neu'));
      now = DateTime.utc(2025, 6, 2);
      fake.requests.clear();
      await run(LastfmImporter.jobType);
      expect(fake.requests.single['from'], '${newest + 1}');
      expect(store.count(source: 'lastfm'), 452);

      // Dauer: Genesis bekannt, Rest unbekannt (aber gemerkt).
      final todo = LastfmDurationJob(db: db, api: account.api()).missing();
      expect(todo, hasLength(452));
      await run(LastfmDurationJob.jobType);
      expect(LastfmDurationJob(db: db, api: account.api()).missing(), isEmpty);
      expect(
        db.raw.select('SELECT duration_ms FROM lastfm_track_info WHERE song_key = ?', [songKey('Justice', 'Genesis')])
            .first['duration_ms'],
        234000,
      );
    });

    test('Daten löschen, erneuter Import holt sie wieder', () async {
      fake.scrobbles = [(1700000000, 'Justice', 'Genesis'), (1700000300, 'Justice', 'D.A.N.C.E.')];
      await run(LastfmImporter.jobType);
      expect(account.deleteData(), 2);
      expect(HistoryStore(db).count(source: 'lastfm'), 0);
      await run(LastfmImporter.jobType);
      expect(HistoryStore(db).count(source: 'lastfm'), 2);
    });
  });

  test('dauerhafter Fehler wird nicht wiederholt', () async {
    final api = LastfmApi(
      ApiClient(baseUri: Uri.parse('http://127.0.0.1:${fake.server.port}/2.0/'), maxRetries: 0),
      _key,
      sleep: (_) async {},
    );
    fake.failNext = (404, 0);
    // error 0 gilt nicht als vorübergehend → LastfmException mit Code 0.
    await expectLater(api.userInfo('tom'), throwsA(isA<LastfmException>()));
  });
}
