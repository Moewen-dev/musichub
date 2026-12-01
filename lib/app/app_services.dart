import 'dart:io';

import 'package:flutter/foundation.dart' show ChangeNotifier;

import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/db/app_database.dart';
import '../core/db/backup_service.dart';
import '../core/jobs/job_queue.dart';
import '../core/log/app_logger.dart';
import '../core/matching/match_engine.dart';
import '../core/matching/match_store.dart';
import '../core/secrets/secret_store.dart';
import '../core/sync/favorites_sync.dart';
import '../core/sync/playlist_sync.dart';
import '../core/sync/sync_remote.dart';
import '../services/lastfm/lastfm_importer.dart';
import '../services/spotify/spotify_history_importer.dart';
import '../platform/secure_secret_store.dart';
import '../services/spotify/spotify_api.dart';
import '../services/spotify/spotify_export_importer.dart';
import '../services/spotify/spotify_importer.dart';
import '../services/spotify/spotify_match_target.dart';
import '../services/tidal/tidal_api.dart';
import '../services/tidal/tidal_importer.dart';
import '../services/tidal/tidal_match_target.dart';
import '../services/tidal/tidal_sync_remote.dart';
import 'app_info.dart';
import 'error_report.dart';
import 'friendly_errors.dart';
import 'language_setting.dart';
import 'lastfm_account.dart';
import 'secret_backend.dart';
import 'update_check.dart';
import 'service_connection.dart';
import 'service_definitions.dart';

/// Alle zentralen Dienste der App, einmal beim Start erzeugt.
class AppServices {
  AppServices._({
    required this.database,
    required this.logger,
    required this.backups,
    required this.jobs,
    required this.secretBackend,
    required this.spotify,
    required this.tidal,
    required this.lastfm,
    this.dataDirectory,
    this.updateChecker,
    this.openUrl = openInBrowser,
    this.useIsolates = true,
  }) {
    syncRemote = _defaultSyncRemote;
    _registerJobs();
  }

  /// Richtet alles im App-Datenordner der Plattform ein.
  static Future<AppServices> initialize() async {
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    String sub(String name) => '${dir.path}${Platform.pathSeparator}$name';

    final logger = AppLogger(directory: Directory(sub('logs')));
    logger.info('app', 'Start, Datenordner: ${dir.path}');

    final database = AppDatabase.open(sub('musichub.db'));
    logger.info('app', 'Datenbank geöffnet, Schema-Version ${database.schemaVersion}');

    final secretBackend = SecretBackend(db: database, system: SecureSecretStore(), logger: logger);
    await secretBackend.init();
    final secrets = secretBackend.store;
    ServiceConnection connection(ServiceDefinition d) =>
        ServiceConnection(d, secrets: secrets, openBrowser: openInBrowser, logger: logger);
    final spotify = connection(spotifyDefinition);
    final tidal = connection(tidalDefinition);
    final lastfm = LastfmAccount(secrets: secrets, db: database, logger: logger);
    await Future.wait([spotify.load(), tidal.load(), lastfm.load()]);

    final services = AppServices._(
      database: database,
      logger: logger,
      backups: BackupService(database, directory: Directory(sub('backups'))),
      jobs: JobQueue(database, logger: logger, describeError: friendlyJobError),
      secretBackend: secretBackend,
      spotify: spotify,
      tidal: tidal,
      lastfm: lastfm,
      dataDirectory: dir,
      updateChecker: updateUrl.isEmpty
          ? null
          : UpdateChecker(db: database, url: Uri.parse(updateUrl), currentVersion: appVersion, logger: logger),
    );
    if (secretBackend.state == SecretState.system) services.markSetupDoneIfConfigured();
    services.jobs.start();
    return services;
  }

  /// Variante für Tests: alles im Arbeitsspeicher bzw. temporär.
  ///
  /// [firstRun]: Einrichtungsassistent beim Start zeigen (sonst gilt die
  /// Einrichtung als erledigt). [system] ersetzt den Schlüsselspeicher.
  factory AppServices.inMemory({bool firstRun = false, SecretBackend Function(AppDatabase db)? secretBackend}) {
    final database = AppDatabase.inMemory();
    final backend = secretBackend?.call(database) ?? SecretBackend(db: database, system: MemorySecretStore());
    if (secretBackend == null) backend.useSystemStore();
    if (!firstRun) database.setMeta(setupDoneKey, '1');
    final secrets = backend.store;
    ServiceConnection connection(ServiceDefinition d) =>
        ServiceConnection(d, secrets: secrets, openBrowser: (_) async {});
    final services = AppServices._(
      database: database,
      logger: AppLogger.silent,
      backups: BackupService(
        database,
        directory: Directory('${Directory.systemTemp.path}${Platform.pathSeparator}musichub_test_backups'),
      ),
      jobs: JobQueue(database, describeError: friendlyJobError),
      secretBackend: backend,
      spotify: connection(spotifyDefinition),
      tidal: connection(tidalDefinition),
      lastfm: LastfmAccount(secrets: secrets, db: database),
      openUrl: (_) async {},
      useIsolates: false,
    );
    services.jobs.start();
    return services;
  }

  final AppDatabase database;

  /// Sprache der Oberfläche (System, Deutsch, Englisch).
  late final LanguageSetting language = LanguageSetting(database);
  final AppLogger logger;
  final BackupService backups;
  final JobQueue jobs;
  final SecretBackend secretBackend;
  SecretStore get secrets => secretBackend.store;

  /// `null`, wenn keine Update-Adresse eingebaut ist (Entwickler-Build).
  final UpdateChecker? updateChecker;

  static const setupDoneKey = 'setup.done';

  /// Erststart: Einrichtungsassistent zeigen.
  bool get needsSetup => database.getMeta(setupDoneKey) == null;

  void markSetupDone() => database.setMeta(setupDoneKey, '1');

  /// Wer schon vor dem Assistenten (M8) eingerichtet hat, bekommt ihn nicht.
  void markSetupDoneIfConfigured() {
    if (!needsSetup) return;
    final hasTracks = database.raw.select('SELECT 1 FROM track LIMIT 1').isNotEmpty;
    if (spotify.hasClientId || tidal.hasClientId || lastfm.isConfigured || hasTracks) markSetupDone();
  }

  /// Nach dem Entsperren des Passwort-Speichers: Anmeldungen neu lesen.
  Future<void> reloadSecrets() async {
    await Future.wait([spotify.load(), tidal.load(), lastfm.load()]);
    markSetupDoneIfConfigured();
  }

  /// Fehlerbericht ohne persönliche Daten (Einstellungen → Info).
  ErrorReport errorReport() {
    String state(ServiceConnection c) => c.isConnected
        ? 'verbunden'
        : c.hasClientId
            ? 'Client-ID eingetragen, nicht verbunden'
            : 'nicht eingerichtet';
    return ErrorReport(
      db: database,
      logDirectory: logger == AppLogger.silent ? null : logger.directory,
      personalNames: [?spotify.userName, ?tidal.userName, ?lastfm.user],
      connections: {
        'Spotify': state(spotify),
        'Tidal': state(tidal),
        'Last.fm': lastfm.isConfigured ? 'eingerichtet' : 'nicht eingerichtet',
        'Schlüsselspeicher': secretBackend.state.name,
      },
    );
  }
  final ServiceConnection spotify;
  final ServiceConnection tidal;
  final LastfmAccount lastfm;
  final Directory? dataDirectory;

  /// Meldet Änderungen an der Bibliothek außerhalb von Jobs (z. B.
  /// Rückgängig per Strg+Z), damit alle Ansichten neu laden.
  final changes = LibraryChanges();

  /// Öffnet Links (Browser bzw. Spotify-/Tidal-App). In Tests ohne Wirkung.
  final Future<void> Function(Uri url) openUrl;

  /// Rechenintensives im Hintergrund-Isolate (in Widget-Tests aus).
  final bool useIsolates;

  /// Link zum Song im Dienst, zum Anhören in der Spotify-/Tidal-App.
  static Uri trackUrl(String service, String serviceTrackId) => service == SpotifyConfig.service
      ? Uri.parse("https://open.spotify.com/track/$serviceTrackId")
      : Uri.parse("https://tidal.com/browse/track/$serviceTrackId");

  void _registerJobs() {
    jobs.register(
      SpotifyImporter.jobType,
      (ctx) => SpotifyImporter(db: database, api: SpotifyApi(spotify.client()), logger: logger).run(ctx),
    );
    jobs.register(
      SpotifyExportImporter.jobType,
      (ctx) => SpotifyExportImporter(db: database, logger: logger).run(ctx),
    );
    jobs.register(
      TidalImporter.jobType,
      (ctx) => TidalImporter(
        db: database,
        api: TidalApi(tidal.client()),
        beforeRemoval: () => backups.create(reason: 'vor-bereinigung'),
        logger: logger,
      ).run(ctx),
    );
    jobs.register(
      SpotifyHistoryImporter.jobType,
      (ctx) => SpotifyHistoryImporter(db: database, logger: logger, useIsolate: useIsolates).run(ctx),
    );
    jobs.register(LastfmImporter.jobType, (ctx) async {
      final user = lastfm.user;
      if (!lastfm.isConfigured || user == null) throw StateError('Last.fm ist nicht eingerichtet');
      await LastfmImporter(db: database, api: lastfm.api(), user: user, logger: logger).run(ctx);
      // Danach die fehlenden Songdauern nachladen (für die Hörzeit).
      if (LastfmDurationJob(db: database, api: lastfm.api()).missing().isNotEmpty) {
        jobs.enqueue(LastfmDurationJob.jobType);
      }
    });
    jobs.register(
      LastfmDurationJob.jobType,
      (ctx) => LastfmDurationJob(db: database, api: lastfm.api(), logger: logger).run(ctx),
    );
    jobs.register(
      MatchJob.jobType,
      (ctx) => MatchJob(store: MatchStore(database), targetFor: matchTarget, logger: logger).run(ctx),
    );
  }

  /// Such-Adapter je Zieldienst für die Matching-Engine.
  MatchTarget matchTarget(String service) => switch (service) {
        SpotifyConfig.service => SpotifyMatchTarget(SpotifyApi(spotify.client())),
        TidalConfig.service => TidalMatchTarget(TidalApi(tidal.client())),
        _ => throw ArgumentError('Unbekannter Dienst: $service'),
      };

  /// Dienste, in die schon geschrieben werden kann (M6: Tidal zuerst).
  static const syncServices = {TidalConfig.service};

  /// Schreib-Adapter je Zieldienst. In Tests austauschbar.
  SyncRemote Function(String service) syncRemote = _noRemote;

  static SyncRemote _noRemote(String service) => throw UnsupportedError('Sync nach $service folgt');

  SyncRemote _defaultSyncRemote(String service) => switch (service) {
        TidalConfig.service => TidalSyncRemote(TidalApi(tidal.client())),
        _ => throw UnsupportedError('Sync nach $service folgt'),
      };

  /// Sync einer Playlist, mit Auto-Backup vor jedem Lauf.
  PlaylistSync playlistSync(String service) => PlaylistSync(
        db: database,
        remote: syncRemote(service),
        beforeSync: () => backups.create(reason: 'vor-sync'),
        logger: logger,
      );

  FavoritesSync favoritesSync(String service) => FavoritesSync(
        db: database,
        remote: syncRemote(service),
        beforeSync: () => backups.create(reason: 'vor-sync'),
        logger: logger,
      );

  /// Verbindung zu einem Zieldienst (für Anzeige „verbunden?“).
  ServiceConnection connectionFor(String service) => service == SpotifyConfig.service ? spotify : tidal;

  /// Öffnet eine Adresse im Standardbrowser.
  static Future<void> openInBrowser(Uri url) async {
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      throw StateError('Browser konnte nicht geöffnet werden: $url');
    }
  }

  void dispose() {
    jobs.dispose();
    changes.dispose();
    spotify.dispose();
    tidal.dispose();
    lastfm.dispose();
    updateChecker?.close();
    secretBackend.dispose();
    database.close();
  }
}

/// Siehe [AppServices.changes].
class LibraryChanges extends ChangeNotifier {
  void notify() => notifyListeners();
}
