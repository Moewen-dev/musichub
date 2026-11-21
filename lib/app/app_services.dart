import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../core/db/app_database.dart';
import '../core/db/backup_service.dart';
import '../core/jobs/job_queue.dart';
import '../core/log/app_logger.dart';
import '../core/secrets/secret_store.dart';
import '../platform/secure_secret_store.dart';

/// Alle zentralen Dienste der App, einmal beim Start erzeugt.
class AppServices {
  AppServices({
    required this.database,
    required this.logger,
    required this.backups,
    required this.jobs,
    required this.secrets,
    this.dataDirectory,
  });

  /// Richtet alles im App-Datenordner der Plattform ein.
  static Future<AppServices> initialize() async {
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    String sub(String name) => '${dir.path}${Platform.pathSeparator}$name';

    final logger = AppLogger(directory: Directory(sub('logs')));
    logger.info('app', 'Start, Datenordner: ${dir.path}');

    final database = AppDatabase.open(sub('musichub.db'));
    logger.info('app', 'Datenbank geöffnet, Schema-Version ${database.schemaVersion}');

    final jobs = JobQueue(database, logger: logger)..start();

    return AppServices(
      database: database,
      logger: logger,
      backups: BackupService(database, directory: Directory(sub('backups'))),
      jobs: jobs,
      secrets: SecureSecretStore(),
      dataDirectory: dir,
    );
  }

  /// Variante für Tests: alles im Arbeitsspeicher bzw. temporär.
  factory AppServices.inMemory() {
    final database = AppDatabase.inMemory();
    return AppServices(
      database: database,
      logger: AppLogger.silent,
      backups: BackupService(
        database,
        directory: Directory('${Directory.systemTemp.path}${Platform.pathSeparator}musichub_test_backups'),
      ),
      jobs: JobQueue(database)..start(),
      secrets: MemorySecretStore(),
    );
  }

  final AppDatabase database;
  final AppLogger logger;
  final BackupService backups;
  final JobQueue jobs;
  final SecretStore secrets;
  final Directory? dataDirectory;

  void dispose() {
    jobs.dispose();
    database.close();
  }
}
