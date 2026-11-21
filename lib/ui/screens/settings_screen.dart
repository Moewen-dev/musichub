import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.services});

  final AppServices services;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _backupRunning = false;

  AppServices get _s => widget.services;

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dataDir = _s.dataDirectory?.path;
    final backupCount = _s.backups.list().length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Einstellungen', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 16),
        const _Section(
          title: 'Dienste',
          children: [
            ListTile(
              leading: Icon(Icons.link),
              title: Text('Dienste verbinden'),
              subtitle: Text('Spotify und Tidal folgen in M2/M3.'),
              enabled: false,
            ),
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
          title: 'Info',
          children: [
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
