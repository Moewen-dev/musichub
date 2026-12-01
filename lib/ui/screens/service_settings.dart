import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/friendly_errors.dart';
import '../../app/service_connection.dart';
import '../../core/library/library_query.dart';
import '../widgets/service_logo.dart';
import '../../l10n/l10n.dart';

/// Zusätzliche Aktion, die unabhängig von der Anmeldung verfügbar ist
/// (z. B. Datenexport importieren).
class ServiceExtraAction {
  const ServiceExtraAction({required this.label, required this.icon, required this.onPressed});
  final String label;
  final IconData icon;
  final Future<void> Function() onPressed;
}

/// Einrichtung, Verbindung und Import für einen Dienst (Spotify, Tidal …).
class ServiceSettings extends StatefulWidget {
  const ServiceSettings({
    super.key,
    required this.services,
    required this.connection,
    required this.color,
    required this.redirectUri,
    required this.dashboardUrl,
    required this.setupSteps,
    required this.importJobType,
    this.note,
    this.extraActions = const [],
  });

  final AppServices services;
  final ServiceConnection connection;
  final Color color;
  final Uri redirectUri;
  final Uri dashboardUrl;

  /// Schritt 1 der Anleitung (wo die App angelegt wird).
  final String setupSteps;
  final String importJobType;
  final String? note;
  final List<ServiceExtraAction> extraActions;

  @override
  State<ServiceSettings> createState() => _ServiceSettingsState();
}

class _ServiceSettingsState extends State<ServiceSettings> {
  late final _clientId = TextEditingController(text: widget.connection.clientId ?? '');
  String? _clientIdError;
  bool _busy = false;

  ServiceConnection get _c => widget.connection;
  String get _label => _c.definition.label;

  @override
  void dispose() {
    _clientId.dispose();
    super.dispose();
  }

  void _snack(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _run(Future<void> Function() action, {required String errorPrefix}) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e, stack) {
      widget.services.logger.error(_c.definition.id, errorPrefix, e, stack);
      if (mounted) _snack('$errorPrefix: ${friendlyError(e, service: _label)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveClientId() async {
    final l = context.l10n;
    try {
      await _c.setClientId(_clientId.text);
      setState(() => _clientIdError = null);
      _snack(l.clientIdSaved);
    } on ArgumentError catch (e) {
      setState(() => _clientIdError = e.message as String?);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final theme = Theme.of(context);
        final liked = LibraryQuery(widget.services.database).likedCount(_c.definition.id);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              leading: ServiceLogo(_c.definition.id),
              title: Text(_label),
              subtitle: Text(
                _c.isConnected
                    ? '${_c.userName == null ? context.l10n.connected : context.l10n.connectedAs(_c.userName!)} · ${context.l10n.likedInLibrary(liked)}'
                    : _c.hasClientId
                        ? context.l10n.notConnected
                        : context.l10n.notSetUp,
              ),
            ),
            if (!_c.isConnected)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.l10n.setupOnce, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 4),
                    Text('1. ${widget.setupSteps}\n2. ${context.l10n.enterRedirectUri}'),
                    Row(
                      children: [
                        Expanded(child: SelectableText(widget.redirectUri.toString())),
                        IconButton(
                          tooltip: context.l10n.copy,
                          icon: const Icon(Icons.copy, size: 18),
                          onPressed: () async {
                            final copied = context.l10n.redirectUriCopied;
                            await Clipboard.setData(ClipboardData(text: widget.redirectUri.toString()));
                            _snack(copied);
                          },
                        ),
                      ],
                    ),
                    Text('3. ${context.l10n.pasteClientId}'),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _clientId,
                            decoration: InputDecoration(
                              labelText: context.l10n.clientIdLabel(_label),
                              border: const OutlineInputBorder(),
                              isDense: true,
                              errorText: _clientIdError,
                            ),
                            onSubmitted: (_) => _saveClientId(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(onPressed: _saveClientId, child: Text(context.l10n.save)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    TextButton.icon(
                      onPressed: () => AppServices.openInBrowser(widget.dashboardUrl),
                      icon: const Icon(Icons.open_in_new, size: 16),
                      label: Text(context.l10n.openDeveloperPortal(_label)),
                    ),
                    if (widget.note != null) Text(widget.note!, style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (!_c.isConnected)
                    FilledButton.icon(
                      onPressed: _busy || !_c.hasClientId
                          ? null
                          : () => _run(_c.connect, errorPrefix: context.l10n.loginFailed),
                      icon: const Icon(Icons.login),
                      label: Text(context.l10n.connectWith(_label)),
                    ),
                  if (_c.isConnected) ...[
                    FilledButton.icon(
                      onPressed: () => widget.services.jobs.enqueue(widget.importJobType),
                      icon: const Icon(Icons.download),
                      label: Text(context.l10n.importLibrary(_label)),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _run(_c.disconnect, errorPrefix: context.l10n.disconnectFailed),
                      icon: const Icon(Icons.logout),
                      label: Text(context.l10n.disconnect),
                    ),
                  ],
                  for (final a in widget.extraActions)
                    OutlinedButton.icon(
                      onPressed: () => _run(a.onPressed, errorPrefix: a.label),
                      icon: Icon(a.icon),
                      label: Text(a.label),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
