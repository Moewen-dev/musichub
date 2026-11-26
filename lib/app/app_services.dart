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
import '../platform/secure_secret_store.dart';
import '../services/spotify/spotify_api.dart';
import '../services/spotify/spotify_export_importer.dart';
import '../services/spotify/spotify_importer.dart';
import '../services/spotify/spotify_match_target.dart';
import '../services/tidal/tidal_api.dart';
import '../services/tidal/tidal_importer.dart';
import '../services/tidal/tidal_match_target.dart';
import '../services/tidal/tidal_sync_remote.dart';
import 'service_connection.dart';
import 'service_definitions.dart';

/// Alle zentralen Dienste der App, einmal beim Start erzeugt.
class AppServices {
  AppServices._({
    required this.database,
    required this.logger,
    required this.backups,
    required this.jobs,
    required this.secrets,
    required this.spotify,
    required this.tidal,
    this.dataDirectory,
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

    final secrets = SecureSecretStore();
    ServiceConnection connection(ServiceDefinition d) =>
        ServiceConnection(d, secrets: secrets, openBrowser: openInBrowser, logger: logger);
    final spotify = connection(spotifyDefinition);
    final tidal = connection(tidalDefinition);
    await Future.wait([spotify.load(), tidal.load()]);

    final services = AppServices._(
      database: database,
      logger: logger,
      backups: BackupService(database, directory: Directory(sub('backups'))),
      jobs: JobQueue(database, logger: logger),
      secrets: secrets,
      spotify: spotify,
      tidal: tidal,
      dataDirectory: dir,
    );
    services.jobs.start();
    return services;
  }

  /// Variante für Tests: alles im Arbeitsspeicher bzw. temporär.
  factory AppServices.inMemory() {
    final database = AppDatabase.inMemory();
    final secrets = MemorySecretStore();
    ServiceConnection connection(ServiceDefinition d) =>
        ServiceConnection(d, secrets: secrets, openBrowser: (_) async {});
    final services = AppServices._(
      database: database,
      logger: AppLogger.silent,
      backups: BackupService(
        database,
        directory: Directory('${Directory.systemTemp.path}${Platform.pathSeparator}musichub_test_backups'),
      ),
      jobs: JobQueue(database),
      secrets: secrets,
      spotify: connection(spotifyDefinition),
      tidal: connection(tidalDefinition),
      openUrl: (_) async {},
      useIsolates: false,
    );
    services.jobs.start();
    return services;
  }

  final AppDatabase database;
  final AppLogger logger;
  final BackupService backups;
  final JobQueue jobs;
  final SecretStore secrets;
  final ServiceConnection spotify;
  final ServiceConnection tidal;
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
    database.close();
  }
}

/// Siehe [AppServices.changes].
class LibraryChanges extends ChangeNotifier {
  void notify() => notifyListeners();
}
