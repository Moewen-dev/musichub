import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/friendly_errors.dart';
import '../../core/history/history_store.dart';
import '../../services/lastfm/lastfm_api.dart';
import '../../services/lastfm/lastfm_importer.dart';

/// Last.fm einrichten (Nutzername + eigener API-Key) und Scrobbles
/// importieren. Quelle für die Tidal-Hörhistorie.
class LastfmSettings extends StatefulWidget {
  const LastfmSettings({super.key, required this.services});

  final AppServices services;

  @override
  State<LastfmSettings> createState() => _LastfmSettingsState();
}

class _LastfmSettingsState extends State<LastfmSettings> {
  late final _user = TextEditingController(text: _s.lastfm.user ?? '');
  final _key = TextEditingController();
  String? _error;
  bool _busy = false;

  AppServices get _s => widget.services;

  @override
  void initState() {
    super.initState();
    _s.lastfm.addListener(_changed);
  }

  @override
  void dispose() {
    _s.lastfm.removeListener(_changed);
    _user.dispose();
    _key.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _connect() async {
    final user = _user.text.trim(), key = _key.text.trim();
    if (!LastfmConfig.isValidUser(user)) {
      setState(() => _error = 'Bitte deinen Last.fm-Nutzernamen eingeben.');
      return;
    }
    if (!LastfmConfig.isValidApiKey(key)) {
      setState(() => _error = 'Ein Last.fm-API-Key besteht aus 32 Zeichen (0–9, a–f).');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      final info = await _s.lastfm.connect(user, key);
      _key.clear();
      messenger.showSnackBar(SnackBar(
        content: Text('Last.fm verbunden: ${info.name} (${info.playcount} Scrobbles)'),
      ));
    } on LastfmException catch (e) {
      setState(() => _error = e.userMessage);
    } catch (e) {
      _s.logger.error('lastfm', 'Verbinden fehlgeschlagen', e);
      setState(() => _error = friendlyError(e, service: 'Last.fm'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteData() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Last.fm-Daten löschen?'),
        content: const Text(
          'Alle aus Last.fm importierten Scrobbles werden aus den Statistiken entfernt. '
          'Ein erneuter Import holt sie wieder.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Löschen')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final n = _s.lastfm.deleteData();
    _s.changes.notify();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$n Scrobbles gelöscht')));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final account = _s.lastfm;
    final count = HistoryStore(_s.database).count(source: HistoryStore.lastfm);
    final last = HistoryStore(_s.database).latest(HistoryStore.lastfm)?.toLocal();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.graphic_eq, color: Color(0xFFD51007)),
              const SizedBox(width: 12),
              Text('Last.fm', style: theme.textTheme.titleMedium),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  account.isConfigured ? 'verbunden als ${account.user}' : 'nicht eingerichtet',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Für die Tidal-Hörhistorie: Tidal scrobbelt zu Last.fm (in der Tidal-App unter '
            'Einstellungen → Last.fm verbinden). Die App liest die Scrobbles mit deinem eigenen API-Key.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          if (!account.isConfigured) ...[
            Text(
              'API-Key anlegen: auf last.fm/api/account/create ein Formular ausfüllen '
              '(Name z. B. „MusicHub privat“, Callback leer lassen). Angezeigt wird der „API key“.',
              style: theme.textTheme.bodySmall,
            ),
            TextButton.icon(
              onPressed: () => _s.openUrl(LastfmConfig.createKeyUrl),
              icon: const Icon(Icons.open_in_new, size: 16),
              label: const Text('API-Key anlegen'),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 200,
                  child: TextField(
                    controller: _user,
                    decoration: const InputDecoration(labelText: 'Last.fm-Nutzername', isDense: true),
                  ),
                ),
                SizedBox(
                  width: 320,
                  child: TextField(
                    controller: _key,
                    decoration: const InputDecoration(labelText: 'API-Key', isDense: true),
                    onSubmitted: (_) => _connect(),
                  ),
                ),
                FilledButton(
                  onPressed: _busy ? null : _connect,
                  child: _busy
                      ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Verbinden'),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
          ] else ...[
            Text(
              count == 0
                  ? 'Noch nichts importiert.'
                  : '$count Scrobbles importiert, neuester vom ${last!.day}.${last.month}.${last.year}.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () => _s.jobs.enqueue(LastfmImporter.jobType),
                  icon: const Icon(Icons.download),
                  label: Text(count == 0 ? 'Hörhistorie importieren' : 'Neue Scrobbles holen'),
                ),
                OutlinedButton(onPressed: () => _s.lastfm.disconnect(), child: const Text('Trennen')),
                if (count > 0)
                  TextButton(onPressed: _deleteData, child: const Text('Last.fm-Daten löschen')),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
