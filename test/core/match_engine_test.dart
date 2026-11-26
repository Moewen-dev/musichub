import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/db/app_database.dart';
import 'package:musichub/core/jobs/job_queue.dart';
import 'package:musichub/core/library/library_query.dart';
import 'package:musichub/core/library/library_writer.dart';
import 'package:musichub/core/matching/match_engine.dart';
import 'package:musichub/core/matching/match_scorer.dart';
import 'package:musichub/core/matching/match_store.dart';
import 'package:musichub/core/model/remote.dart';
import 'package:musichub/core/net/api_client.dart';

/// Zieldienst „tidal“ ohne Netzwerk.
class FakeTarget implements MatchTarget {
  final isrc = <String, List<RemoteTrack>>{};
  final results = <String, List<RemoteTrack>>{}; // normalisierter Titel → Treffer
  final calls = <String>[];
  ApiException? failWith;

  @override
  String get service => 'tidal';

  @override
  Future<List<RemoteTrack>> byIsrc(String code) async {
    calls.add('isrc:$code');
    return isrc[code] ?? const [];
  }

  @override
  Future<List<RemoteTrack>> search(MatchInput query) async {
    calls.add('search:${query.normTitle.base}');
    if (failWith != null) throw failWith!;
    return results[query.normTitle.base] ?? const [];
  }
}

RemoteTrack tidal(String id, String title, String artist,
        {int sec = 200, String? isrc, String? version, String album = 'Album', bool available = true}) =>
    RemoteTrack(
      service: 'tidal',
      id: id,
      title: title,
      version: version,
      artists: [RemoteArtist(id: 'ar-$artist', name: artist)],
      album: RemoteAlbum(id: 'al-$album', title: album),
      durationMs: sec * 1000,
      isrc: isrc,
      available: available,
    );

RemoteTrack spotify(String id, String title, String artist, {int? sec = 200, String? isrc, String album = 'Album'}) =>
    RemoteTrack(
      service: 'spotify',
      id: id,
      title: title,
      artists: [RemoteArtist(name: artist)],
      album: RemoteAlbum(title: album),
      durationMs: sec == null ? null : sec * 1000,
      isrc: isrc,
    );

void main() {
  late AppDatabase db;
  late LibraryWriter writer;
  late MatchStore store;
  late FakeTarget target;

  setUp(() {
    db = AppDatabase.inMemory();
    writer = LibraryWriter(db);
    store = MatchStore(db);
    target = FakeTarget();
  });
  tearDown(() => db.close());

  MatchEngine engine({bool remote = true}) => MatchEngine(store, 'tidal', target: remote ? target : null);

  test('lokaler Treffer: Spotify-Export ↔ importierter Tidal-Track, ohne Suche im Dienst', () async {
    final s = writer.upsertTrack(spotify('s1', 'Here Comes the Sun - Remastered 2009', 'The Beatles', sec: null));
    writer.upsertTrack(tidal('t1', 'Here Comes the Sun', 'The Beatles', version: 'Remastered 2009', sec: 185));
    expect(store.pendingTrackIds('tidal'), [s]);

    expect(await engine().matchTrack(s), MatchDecision.auto);
    expect(target.calls, isEmpty);
    expect(store.resolve(s, 'tidal'), 't1');
    expect(store.pendingCount('tidal'), 0);
  });

  test('ISRC-Suche im Dienst: Treffer wird gemerkt, aber nicht in die Bibliothek übernommen', () async {
    final s = writer.upsertTrack(spotify('s1', 'One More Time', 'Daft Punk', isrc: 'GBDUW0000059'));
    target.isrc['GBDUW0000059'] = [tidal('t9', 'One More Time', 'Daft Punk', isrc: 'GBDUW0000059')];

    expect(await engine().matchTrack(s), MatchDecision.auto);
    expect(target.calls, ['isrc:GBDUW0000059']);
    expect(store.resolve(s, 'tidal'), 't9');
    final m = db.raw.select('SELECT method, confidence FROM match WHERE track_id = ?', [s]).single;
    expect(m['method'], 'isrc');
    expect(m['confidence'], 1.0);
    expect(LibraryQuery(db).trackCount(), 1);
    expect(db.raw.select("SELECT track_id FROM service_track WHERE service_track_id = 't9'").single['track_id'],
        isNull);
  });

  test('mehrere ISRC-Treffer: passende Dauer gewinnt', () async {
    final s = writer.upsertTrack(spotify('s1', 'Song', 'X', isrc: 'ISRC1', sec: 200));
    target.isrc['ISRC1'] = [
      tidal('comp', 'Song', 'X', isrc: 'ISRC1', sec: 230, album: 'Best of'),
      tidal('orig', 'Song', 'X', isrc: 'ISRC1', sec: 200),
    ];
    await engine().matchTrack(s);
    expect(store.resolve(s, 'tidal'), 'orig');
  });

  test('unsicherer Treffer → Prüfliste → bestätigen', () async {
    final s = writer.upsertTrack(spotify('s1', 'Halo', 'Beyoncé', sec: 261));
    target.results['halo'] = [
      tidal('live', 'Halo', 'Beyoncé', version: 'Live', sec: 262),
      tidal('other', 'Hello', 'Adele', sec: 295),
    ];

    expect(await engine().matchTrack(s), MatchDecision.review);
    expect(store.resolve(s, 'tidal'), isNull);
    final items = store.reviewItems();
    expect(items, hasLength(1));
    expect(items.single.candidates.map((c) => c.serviceTrackId), ['live']);
    expect(items.single.candidates.single.input.displayTitle, 'Halo (Live)');
    expect(store.stats('tidal').review, 1);

    store.confirm(s, 'tidal', 'live');
    expect(store.resolve(s, 'tidal'), 'live');
    expect(store.reviewItems(), isEmpty);
    expect(store.stats('tidal').confirmed, 1);
    expect(store.pendingCount('tidal', retryNotFound: true), 0);
  });

  test('Zuordnungen gelöschter Songs zählen nicht mit', () async {
    final s = writer.upsertTrack(spotify('s1', 'Halo', 'Beyoncé', sec: 261));
    target.results['halo'] = [tidal('live', 'Halo', 'Beyoncé', version: 'Live', sec: 262)];
    await engine().matchTrack(s);
    store.confirm(s, 'tidal', 'live');
    expect(store.stats('tidal').confirmed, 1);

    store.db.raw.execute('UPDATE track SET deleted_at = 1 WHERE id = ?', [s]);
    expect(store.stats('tidal').confirmed, 0);
  });

  test('nichts gefunden → „nicht gefunden“, erneut suchen möglich', () async {
    final s = writer.upsertTrack(spotify('s1', 'Obscure B-Side', 'Unknown Band'));
    target.results['obscure b side'] = [tidal('x', 'Totally Different', 'Someone Else')];

    expect(await engine().matchTrack(s), MatchDecision.none);
    expect(store.stats('tidal').missing, 1);
    expect(store.pendingCount('tidal'), 0);
    expect(store.pendingCount('tidal', retryNotFound: true), 1);
  });

  test('„gibt es nicht“ bleibt auch beim erneuten Suchen bestehen', () async {
    final s = writer.upsertTrack(spotify('s1', 'Halo', 'Beyoncé', sec: 261));
    target.results['halo'] = [tidal('live', 'Halo', 'Beyoncé', version: 'Live', sec: 262)];
    await engine().matchTrack(s);

    store.markMissing(s, 'tidal');
    expect(store.reviewItems(), isEmpty);
    expect(store.pendingCount('tidal', retryNotFound: true), 0);
    store.saveResult(s, 'tidal', const [], MatchDecision.none);
    expect(db.raw.select('SELECT reason FROM match_miss').single['reason'], 'confirmed_missing');
  });

  test('nur lokal: ohne Treffer wird nichts gespeichert', () async {
    final s = writer.upsertTrack(spotify('s1', 'Song', 'X'));
    expect(await engine(remote: false).matchTrack(s), isNull);
    expect(store.pendingCount('tidal'), 1);
  });

  test('Tracks aus dem Zieldienst selbst sind nie offen', () {
    writer.upsertTrack(tidal('t1', 'Song', 'X'));
    expect(store.pendingCount('tidal'), 0);
    expect(store.pendingCount('spotify'), 1);
  });

  group('Job', () {
    late JobQueue queue;

    setUp(() {
      queue = JobQueue(db)
        ..register(MatchJob.jobType, (ctx) => MatchJob(store: store, targetFor: (_) => target).run(ctx))
        ..start();
    });
    tearDown(() => queue.dispose());

    test('gleicht alle offenen Songs ab', () async {
      for (var i = 0; i < 450; i++) {
        writer.upsertTrack(spotify('s$i', 'Song $i', 'Artist ${i % 7}', isrc: 'ISRC$i'));
        if (i.isEven) target.isrc['ISRC$i'] = [tidal('t$i', 'Song $i', 'Artist ${i % 7}', isrc: 'ISRC$i')];
      }
      final id = queue.enqueue(MatchJob.jobType, MatchJob.payload('tidal'));
      await queue.idle();
      expect(queue.status(id)!.status, JobStatus.done);
      final stats = store.stats('tidal');
      expect(stats.auto, 225);
      expect(stats.missing, 225);
      expect(stats.pending, 0);
    });

    test('ungültige Suchanfrage überspringt nur den Song, 401 bricht ab', () async {
      writer.upsertTrack(spotify('s1', 'A', 'X'));
      writer.upsertTrack(spotify('s2', 'B', 'X'));
      target.failWith = ApiException('GET', Uri.parse('https://x/search'), 400, 'bad');
      final ok = queue.enqueue(MatchJob.jobType, MatchJob.payload('tidal'));
      await queue.idle();
      expect(queue.status(ok)!.status, JobStatus.done);
      expect(store.pendingCount('tidal'), 2);

      target.failWith = ApiException('GET', Uri.parse('https://x/search'), 401, 'expired');
      final failed = queue.enqueue(MatchJob.jobType, MatchJob.payload('tidal'));
      await queue.idle();
      expect(queue.status(failed)!.status, JobStatus.failed);
    });
  });
}
