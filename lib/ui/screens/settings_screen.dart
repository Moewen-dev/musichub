import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_info.dart';
import '../../app/app_services.dart';
import '../../app/language_setting.dart';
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
import '../../l10n/l10n.dart';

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
    final file = await openFile(acceptedTypeGroups: [
      XTypeGroup(label: context.l10n.spotifyExportZip, extensions: const ['zip']),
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
        SnackBar(content: Text(context.l10n.backupCreated(file.uri.pathSegments.last))),
      );
    } catch (e, stack) {
      _s.logger.error('backup', 'Backup fehlgeschlagen', e, stack);
      messenger.showSnackBar(SnackBar(content: Text(context.l10n.backupFailed('$e'))));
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
    if (info == null) return _snack(context.l10n.upToDate(appVersion));
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.versionAvailable(info.version)),
        content: Text(info.notes ?? context.l10n.youHaveVersion(appVersion)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.updateLater)),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              _s.openUrl(info.url);
            },
            child: Text(context.l10n.updateDownload),
          ),
        ],
      ),
    );
  }

  Future<void> _exportReport() async {
    final report = _s.errorReport();
    final l = context.l10n;
    final location = await getSaveLocation(
      suggestedName: report.suggestedFileName(),
      acceptedTypeGroups: [XTypeGroup(label: l.textFile, extensions: const ['txt'])],
    );
    if (location == null) return;
    try {
      await File(location.path).writeAsString(report.build());
      _s.logger.info('app', 'Fehlerbericht exportiert');
      _snack(l.errorReportSaved);
    } catch (e, stack) {
      _s.logger.error('app', 'Fehlerbericht fehlgeschlagen', e, stack);
      _snack(l.errorReportFailed('$e'));
    }
  }

  String get _secretStorage => switch (_s.secretBackend.state) {
        SecretState.system => context.l10n.secretsSystem,
        SecretState.password => context.l10n.secretsPassword,
        SecretState.session => context.l10n.secretsSession,
        _ => context.l10n.secretsLocked,
      };

  /// Sprache der Oberfläche: System, Deutsch oder Englisch.
  Widget _languageTile(BuildContext context) {
    final l = context.l10n;
    final current = _s.language.value;
    String name(Locale? locale) => switch (locale?.languageCode) {
          'de' => 'Deutsch',
          'en' => 'English',
          _ => l.languageSystem,
        };
    return ListTile(
      leading: const Icon(Icons.translate),
      title: Text(l.language),
      subtitle: Text(name(current)),
      trailing: PopupMenuButton<String>(
        tooltip: l.language,
        icon: const Icon(Icons.expand_more),
        onSelected: (code) => setState(() => _s.language.set(code == 'system' ? null : Locale(code))),
        itemBuilder: (_) => [
          for (final locale in [null, ...LanguageSetting.supported])
            CheckedPopupMenuItem(
              value: locale?.languageCode ?? 'system',
              checked: locale?.languageCode == current?.languageCode,
              child: Text(name(locale)),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dataDir = _s.dataDirectory?.path;
    final backupCount = _s.backups.list().length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (isWideLayout(context)) ...[
          Text(context.l10n.navSettings, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 16),
        ],
        _Section(
          title: context.l10n.servicesSection,
          children: [
            ServiceSettings(
              services: _s,
              connection: _s.tidal,
              color: const Color(0xFF00C8C8),
              redirectUri: TidalConfig.redirectUri,
              dashboardUrl: Uri.parse('https://developer.tidal.com/dashboard'),
              setupSteps: context.l10n.tidalSetupSteps,
              importJobType: TidalImporter.jobType,
              extraActions: [
                ServiceExtraAction(
                  label: context.l10n.transferFavorites('Tidal'),
                  icon: Icons.favorite_border,
                  onPressed: () => showFavoritesSyncDialog(context, _s, TidalConfig.service),
                ),
                ServiceExtraAction(
                  label: context.l10n.syncLogTitle,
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
              setupSteps: context.l10n.spotifySetupSteps,
              importJobType: SpotifyImporter.jobType,
              note: context.l10n.spotifyPremiumNote,
              extraActions: [
                ServiceExtraAction(
                  label: context.l10n.importDataExport,
                  icon: Icons.folder_zip_outlined,
                  onPressed: _importSpotifyExport,
                ),
                ServiceExtraAction(
                  label: context.l10n.importHistoryFile,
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
          title: context.l10n.languageSection,
          children: [_languageTile(context)],
        ),
        const SizedBox(height: 16),
        _Section(
          title: context.l10n.dataSection,
          children: [
            ListTile(
              leading: const Icon(Icons.backup),
              title: Text(context.l10n.createBackupNow),
              subtitle: Text(
                backupCount == 0 ? context.l10n.noBackupsYet : context.l10n.backupsAvailable(backupCount),
              ),
              trailing: _backupRunning
                  ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.chevron_right),
              onTap: _backupRunning ? null : _createBackup,
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.storage),
              title: Text(context.l10n.database),
              subtitle: Text(context.l10n.schemaVersion(_s.database.schemaVersion)),
            ),
            if (dataDir != null) ...[
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: Text(context.l10n.dataFolder),
                subtitle: SelectableText(dataDir),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        _Section(
          title: context.l10n.helpSection,
          children: [
            ListTile(
              leading: const Icon(Icons.assistant_outlined),
              title: Text(context.l10n.openSetupWizard),
              subtitle: Text(context.l10n.openSetupWizardHint),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await showSetupWizard(context, _s);
                if (mounted) setState(() {});
              },
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.bug_report_outlined),
              title: Text(context.l10n.exportErrorReport),
              subtitle: Text(context.l10n.exportErrorReportHint),
              trailing: const Icon(Icons.chevron_right),
              onTap: _exportReport,
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.new_releases_outlined),
              title: Text(context.l10n.versionLabel(appVersion)),
              subtitle: Text(_s.updateChecker == null ? context.l10n.updateCheckOff : context.l10n.checkForUpdates),
              trailing: _checkingUpdate
                  ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : null,
              onTap: _s.updateChecker == null || _checkingUpdate ? null : _checkUpdate,
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.key_outlined),
              title: Text(context.l10n.signInsStored),
              subtitle: Text(_secretStorage),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.devices),
              title: Text(context.l10n.deviceId),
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
