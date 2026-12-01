import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/friendly_errors.dart';
import '../../core/history/history_store.dart';
import '../../services/lastfm/lastfm_api.dart';
import '../../services/lastfm/lastfm_importer.dart';
import '../../l10n/l10n.dart';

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
      setState(() => _error = context.l10n.lastfmEnterUser);
      return;
    }
    if (!LastfmConfig.isValidApiKey(key)) {
      setState(() => _error = context.l10n.lastfmKeyFormat);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    try {
      final info = await _s.lastfm.connect(user, key);
      _key.clear();
      messenger.showSnackBar(SnackBar(
        content: Text(l.lastfmConnected(info.name, info.playcount)),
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
        title: Text(context.l10n.lastfmDeleteTitle),
        content: Text(
          context.l10n.lastfmDeleteText,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(context.l10n.delete)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final n = _s.lastfm.deleteData();
    _s.changes.notify();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.scrobblesDeleted(n))));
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
                  account.isConfigured ? context.l10n.connectedAsLower('${account.user}') : context.l10n.notSetUpLower,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            context.l10n.lastfmIntro,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          if (!account.isConfigured) ...[
            Text(
              context.l10n.lastfmKeyHowto,
              style: theme.textTheme.bodySmall,
            ),
            TextButton.icon(
              onPressed: () => _s.openUrl(LastfmConfig.createKeyUrl),
              icon: const Icon(Icons.open_in_new, size: 16),
              label: Text(context.l10n.createApiKey),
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
                    decoration: InputDecoration(labelText: context.l10n.lastfmUser, isDense: true),
                  ),
                ),
                SizedBox(
                  width: 320,
                  child: TextField(
                    controller: _key,
                    decoration: InputDecoration(labelText: context.l10n.apiKey, isDense: true),
                    onSubmitted: (_) => _connect(),
                  ),
                ),
                FilledButton(
                  onPressed: _busy ? null : _connect,
                  child: _busy
                      ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(context.l10n.connect),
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
                  ? context.l10n.nothingImported
                  : context.l10n.scrobblesImported(count, MaterialLocalizations.of(context).formatCompactDate(last!)),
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
                  label: Text(count == 0 ? context.l10n.importHistory : context.l10n.fetchNewScrobbles),
                ),
                OutlinedButton(onPressed: () => _s.lastfm.disconnect(), child: Text(context.l10n.disconnect)),
                if (count > 0)
                  TextButton(onPressed: _deleteData, child: Text(context.l10n.lastfmDeleteData)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
