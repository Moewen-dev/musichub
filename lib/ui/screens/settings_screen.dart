import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_info.dart';
import '../../app/app_services.dart';
import '../../app/secret_backend.dart';
import '../../services/spotify/spotify_api.dart';
import '../../services/spotify/spotify_export_importer.dart';
import '../../services/spotify/spotify_importer.dart';
import '../../services/tidal/tidal_api.dart';
import '../../services/tidal/tidal_importer.dart';
import '../theme.dart';
import '../widgets/sync_widgets.dart';
import 'lastfm_settings.dart';
import 'service_settings.dart';
import 'setup_wizard.dart';
import 'stats_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.services});

  final AppServices services;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _backupRunning = false;

  AppServices get _s => widget.services;

  Future<void> _importSpotifyExport() async {
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(label: 'Spotify-Datenexport (ZIP)', extensions: ['zip']),
    ]);
    if (file == null) return;
    _s.jobs.enqueue(SpotifyExportImporter.jobType, {'path': file.path});
  }

  Future<void> _createBackup() async {
    setState(() => _backupRunning = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = _s.backups.create();
      _s.logger.info('backup', 'Backup erstellt: ${file.path}');
      messenger.showSnackBar(
        SnackBar(content: Text('Backup erstellt: ${file.uri.pathSegments.last}')),
      );
    } catch (e, stack) {
      _s.logger.error('backup', 'Backup fehlgeschlagen', e, stack);
      messenger.showSnackBar(SnackBar(content: Text('Backup fehlgeschlagen: $e')));
    } finally {
      if (mounted) setState(() => _backupRunning = false);
    }
  }

  bool _checkingUpdate = false;

  void _snack(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _checkUpdate() async {
    final checker = _s.updateChecker;
    if (checker == null) return;
    setState(() => _checkingUpdate = true);
    final info = await checker.check(includeDismissed: true);
    if (!mounted) return;
    setState(() => _checkingUpdate = false);
    if (info == null) return _snack('MusicHub ist aktuell (Version $appVersion).');
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Version ${info.version} ist verfügbar'),
        content: Text(info.notes ?? 'Du hast Version $appVersion.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Später')),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              _s.openUrl(info.url);
            },
            child: const Text('Herunterladen'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportReport() async {
    final report = _s.errorReport();
    final location = await getSaveLocation(
      suggestedName: report.suggestedFileName(),
      acceptedTypeGroups: const [XTypeGroup(label: 'Textdatei', extensions: ['txt'])],
    );
    if (location == null) return;
    try {
      await File(location.path).writeAsString(report.build());
      _s.logger.info('app', 'Fehlerbericht exportiert');
      _snack('Fehlerbericht gespeichert. Du kannst die Datei jetzt weitergeben.');
    } catch (e, stack) {
      _s.logger.error('app', 'Fehlerbericht fehlgeschlagen', e, stack);
      _snack('Fehlerbericht konnte nicht gespeichert werden: $e');
    }
  }

  String get _secretStorage => switch (_s.secretBackend.state) {
        SecretState.system => 'Schlüsselspeicher des Systems',
        SecretState.password => 'mit deinem Passwort verschlüsselt',
        SecretState.session => 'nur bis zum Beenden (nicht gespeichert)',
        _ => 'gesperrt',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dataDir = _s.dataDirectory?.path;
    final backupCount = _s.backups.list().length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (isWideLayout(context)) ...[
          Text('Einstellungen', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 16),
        ],
        _Section(
          title: 'Dienste',
          children: [
            ServiceSettings(
              services: _s,
              connection: _s.tidal,
              color: const Color(0xFF00C8C8),
              redirectUri: TidalConfig.redirectUri,
              dashboardUrl: Uri.parse('https://developer.tidal.com/dashboard'),
              setupSteps: 'Im Tidal-Developer-Portal eine App anlegen und die Scopes '
                  '„user.read, collection.read/write, playlists.read/write, search.read“ aktivieren.',
              importJobType: TidalImporter.jobType,
              extraActions: [
                ServiceExtraAction(
                  label: 'Lieblingssongs nach Tidal übertragen',
                  icon: Icons.favorite_border,
                  onPressed: () => showFavoritesSyncDialog(context, _s, TidalConfig.service),
                ),
                ServiceExtraAction(
                  label: 'Sync-Protokoll',
                  icon: Icons.history,
                  onPressed: () => showSyncLog(context, _s),
                ),
              ],
            ),
            const Divider(height: 1),
            ServiceSettings(
              services: _s,
              connection: _s.spotify,
              color: const Color(0xFF1DB954),
              redirectUri: SpotifyConfig.redirectUri,
              dashboardUrl: Uri.parse('https://developer.spotify.com/dashboard'),
              setupSteps: 'Im Spotify-Developer-Dashboard eine App anlegen (Web API auswählen).',
              importJobType: SpotifyImporter.jobType,
              note: 'Hinweis: Spotify verlangt für eigene Entwickler-Apps ein Premium-Abo des '
                  'App-Besitzers. Ohne Premium: den Datenexport importieren.',
              extraActions: [
                ServiceExtraAction(
                  label: 'Datenexport importieren (ZIP)',
                  icon: Icons.folder_zip_outlined,
                  onPressed: _importSpotifyExport,
                ),
                ServiceExtraAction(
                  label: 'Hörhistorie importieren (ZIP/JSON)',
                  icon: Icons.history,
                  onPressed: () => importSpotifyHistory(_s),
                ),
              ],
            ),
            const Divider(height: 1),
            LastfmSettings(services: _s),
          ],
        ),
        const SizedBox(height: 16),
        _Section(
          title: 'Daten',
          children: [
            ListTile(
              leading: const Icon(Icons.backup),
              title: const Text('Backup jetzt erstellen'),
              subtitle: Text(
                backupCount == 0 ? 'Noch keine Backups' : '$backupCount Backup(s) vorhanden',
              ),
              trailing: _backupRunning
                  ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.chevron_right),
              onTap: _backupRunning ? null : _createBackup,
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.storage),
              title: const Text('Datenbank'),
              subtitle: Text('Schema-Version ${_s.database.schemaVersion}'),
            ),
            if (dataDir != null) ...[
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: const Text('Datenordner'),
                subtitle: SelectableText(dataDir),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        _Section(
          title: 'Hilfe & Info',
          children: [
            ListTile(
              leading: const Icon(Icons.assistant_outlined),
              title: const Text('Einrichtungsassistent öffnen'),
              subtitle: const Text('Dienste Schritt für Schritt verbinden'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await showSetupWizard(context, _s);
                if (mounted) setState(() {});
              },
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.bug_report_outlined),
              title: const Text('Fehlerbericht exportieren'),
              subtitle: const Text('Protokoll ohne Anmeldedaten, Namen oder Songs, zum Weitergeben bei Problemen'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _exportReport,
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.new_releases_outlined),
              title: Text('Version $appVersion'),
              subtitle: Text(_s.updateChecker == null ? 'Update-Prüfung in diesem Build aus' : 'Nach Updates suchen'),
              trailing: _checkingUpdate
                  ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : null,
              onTap: _s.updateChecker == null || _checkingUpdate ? null : _checkUpdate,
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.key_outlined),
              title: const Text('Anmeldungen gespeichert'),
              subtitle: Text(_secretStorage),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.devices),
              title: const Text('Geräte-ID'),
              subtitle: SelectableText(_s.database.deviceId),
            ),
          ],
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(title, style: Theme.of(context).textTheme.titleSmall),
        ),
        Card(child: Column(children: children)),
      ],
    );
  }
}
