import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/friendly_errors.dart';
import '../../app/service_connection.dart';
import '../../core/history/history_store.dart';
import '../../services/lastfm/lastfm_importer.dart';
import '../../services/spotify/spotify_api.dart';
import '../../services/spotify/spotify_export_importer.dart';
import '../../services/spotify/spotify_importer.dart';
import '../../services/tidal/tidal_api.dart';
import '../../services/tidal/tidal_importer.dart';
import 'lastfm_settings.dart';
import 'stats_screen.dart' show importSpotifyHistory;
import '../../l10n/l10n.dart';

/// Öffnet den Einrichtungsassistenten als Vollbild.
Future<void> showSetupWizard(BuildContext context, AppServices services) => Navigator.of(context).push(
      MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => SetupWizard(services: services)),
    );

/// Ein Schritt einer Anleitung. [image] ist ein optionaler Screenshot unter
/// `assets/setup/`; fehlt die Datei, bleibt die Stelle leer.
class GuideStep {
  const GuideStep(this.text, {this.link, this.linkLabel, this.copy, this.image});
  final String text;
  final Uri? link;
  final String? linkLabel;
  final String? copy;
  final String? image;
}

enum _Source { tidal, spotifyApi, spotifyExport, lastfm }

enum _Page { welcome, choose, tidal, spotifyApi, spotifyExport, lastfm, finish }

/// Erststart-Assistent (Pflichtenheft Kap. 3.1 und 9): Dienste wählen,
/// Schritt für Schritt einrichten, Verbindung testen, ersten Import starten.
class SetupWizard extends StatefulWidget {
  const SetupWizard({super.key, required this.services});

  final AppServices services;

  @override
  State<SetupWizard> createState() => _SetupWizardState();
}

class _SetupWizardState extends State<SetupWizard> {
  late final Set<_Source> _sources = {
    if (_s.tidal.hasClientId) _Source.tidal,
    if (_s.spotify.hasClientId) _Source.spotifyApi,
    if (_s.lastfm.isConfigured) _Source.lastfm,
  };
  var _index = 0;

  AppServices get _s => widget.services;

  List<_Page> get _pages => [
        _Page.welcome,
        _Page.choose,
        if (_sources.contains(_Source.tidal)) _Page.tidal,
        if (_sources.contains(_Source.spotifyApi)) _Page.spotifyApi,
        if (_sources.contains(_Source.spotifyExport)) _Page.spotifyExport,
        if (_sources.contains(_Source.lastfm)) _Page.lastfm,
        _Page.finish,
      ];

  void _go(int delta) => setState(() => _index = (_index + delta).clamp(0, _pages.length - 1));

  void _close() {
    _s.markSetupDone();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final pages = _pages;
    final page = pages[_index];
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.wizardTitle),
        automaticallyImplyLeading: false,
        actions: [
          if (page != _Page.finish)
            TextButton(onPressed: _close, child: Text(context.l10n.setUpLater)),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(value: (_index + 1) / pages.length),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            key: ValueKey(page),
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
            children: [
              Text(context.l10n.stepOf(_index + 1, pages.length), style: theme.textTheme.labelMedium),
              const SizedBox(height: 4),
              ..._content(page),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: Row(
            children: [
              if (_index > 0) OutlinedButton(onPressed: () => _go(-1), child: Text(context.l10n.back)),
              const Spacer(),
              if (page == _Page.finish)
                FilledButton.icon(onPressed: _finish, icon: const Icon(Icons.check), label: Text(context.l10n.done))
              else
                FilledButton(
                  onPressed: page == _Page.choose && _sources.isEmpty ? null : () => _go(1),
                  child: Text(page == _Page.welcome ? context.l10n.letsGo : context.l10n.next),
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content(_Page page) => switch (page) {
        _Page.welcome => _welcome(),
        _Page.choose => _choose(),
        _Page.tidal => [
            _ServiceSetup(
              key: const ValueKey('tidal'),
              services: _s,
              connection: _s.tidal,
              redirectUri: TidalConfig.redirectUri,
              ownApp: tidalGuide(context.l10n),
            ),
          ],
        _Page.spotifyApi => [
            _ServiceSetup(
              key: const ValueKey('spotify'),
              services: _s,
              connection: _s.spotify,
              redirectUri: SpotifyConfig.redirectUri,
              ownApp: spotifyGuide(context.l10n),
              sharedApp: spotifySharedGuide(context.l10n),
              troubleshooting: spotifyTroubleshooting(context.l10n),
            ),
          ],
        _Page.spotifyExport => _spotifyExport(),
        _Page.lastfm => _lastfm(),
        _Page.finish => [_FinishPage(key: _finishKey, services: _s)],
      };

  final _finishKey = GlobalKey<_FinishPageState>();

  void _finish() {
    _finishKey.currentState?.startImports();
    _close();
  }

  List<Widget> _welcome() {
    final theme = Theme.of(context);
    return [
      Text(context.l10n.welcomeTitle, style: theme.textTheme.headlineMedium),
      const SizedBox(height: 16),
      Text(
        context.l10n.welcomeText,
      ),
      const SizedBox(height: 16),
      _Hint(
        icon: Icons.info_outline,
        text: context.l10n.welcomeDevAppHint,
      ),
      const SizedBox(height: 16),
      Text(context.l10n.welcomeSkipHint),
    ];
  }

  List<Widget> _choose() {
    final theme = Theme.of(context);
    Widget option(_Source source, String title, String subtitle) => CheckboxListTile(
          value: _sources.contains(source),
          onChanged: (on) => setState(() => on! ? _sources.add(source) : _sources.remove(source)),
          title: Text(title),
          subtitle: Text(subtitle),
        );
    return [
      Text(context.l10n.whichServices, style: theme.textTheme.headlineSmall),
      const SizedBox(height: 8),
      Text(context.l10n.chooseServices),
      const SizedBox(height: 8),
      Card(
        child: Column(
          children: [
            option(_Source.tidal, 'Tidal', context.l10n.optionTidal),
            option(
              _Source.spotifyApi,
              context.l10n.optionSpotifyApiTitle,
              context.l10n.optionSpotifyApi,
            ),
            option(
              _Source.spotifyExport,
              context.l10n.optionSpotifyExportTitle,
              context.l10n.optionSpotifyExport,
            ),
            option(
              _Source.lastfm,
              'Last.fm',
              context.l10n.optionLastfm,
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _spotifyExport() {
    final theme = Theme.of(context);
    return [
      Text(context.l10n.spotifyExportTitle, style: theme.textTheme.headlineSmall),
      const SizedBox(height: 8),
      Text(
        context.l10n.spotifyExportIntro,
      ),
      const SizedBox(height: 16),
      _Steps(steps: spotifyExportGuide(context.l10n)),
      const SizedBox(height: 16),
      Text(context.l10n.haveFilesAlready, style: theme.textTheme.titleSmall),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: () async {
              final file = await openFile(acceptedTypeGroups: [
                XTypeGroup(label: context.l10n.spotifyAccountDataZip, extensions: const ['zip']),
              ]);
              if (file != null) _s.jobs.enqueue(SpotifyExportImporter.jobType, {'path': file.path});
            },
            icon: const Icon(Icons.folder_zip_outlined),
            label: Text(context.l10n.importAccountData),
          ),
          OutlinedButton.icon(
            onPressed: () => importSpotifyHistory(_s),
            icon: const Icon(Icons.history),
            label: Text(context.l10n.importHistoryFile),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(context.l10n.exportLaterHint),
    ];
  }

  List<Widget> _lastfm() {
    final theme = Theme.of(context);
    return [
      Text('Last.fm', style: theme.textTheme.headlineSmall),
      const SizedBox(height: 8),
      Text(
        context.l10n.lastfmWizardIntro,
      ),
      const SizedBox(height: 16),
      _Steps(steps: lastfmGuide(context.l10n)),
      const SizedBox(height: 16),
      Card(child: LastfmSettings(services: _s)),
    ];
  }
}

/// Anleitung + Client-ID + „Verbinden und testen“ für Spotify oder Tidal.
class _ServiceSetup extends StatefulWidget {
  const _ServiceSetup({
    super.key,
    required this.services,
    required this.connection,
    required this.redirectUri,
    required this.ownApp,
    this.sharedApp,
    this.troubleshooting = const [],
  });

  final AppServices services;
  final ServiceConnection connection;
  final Uri redirectUri;
  final List<GuideStep> ownApp;

  /// Weg A: Client-ID von jemand anderem (nur Spotify).
  final List<GuideStep>? sharedApp;
  final List<(String, String)> troubleshooting;

  @override
  State<_ServiceSetup> createState() => _ServiceSetupState();
}

class _ServiceSetupState extends State<_ServiceSetup> {
  late final _clientId = TextEditingController(text: _c.clientId ?? '');
  var _shared = false;
  String? _clientIdError;
  String? _error;
  bool _waiting = false;
  Completer<void>? _cancel;

  ServiceConnection get _c => widget.connection;
  String get _label => _c.definition.label;

  @override
  void initState() {
    super.initState();
    _c.addListener(_changed);
  }

  @override
  void dispose() {
    _c.removeListener(_changed);
    _cancel?.complete();
    _clientId.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _connect() async {
    try {
      await _c.setClientId(_clientId.text);
    } on ArgumentError catch (e) {
      setState(() => _clientIdError = e.message as String?);
      return;
    }
    final cancel = _cancel = Completer<void>();
    setState(() {
      _clientIdError = null;
      _error = null;
      _waiting = true;
    });
    try {
      await _c.connect(cancel: cancel.future);
      await _c.test();
    } catch (e, stack) {
      widget.services.logger.warning(_c.definition.id, 'Einrichtung: Verbindung fehlgeschlagen', e, stack);
      if (mounted) setState(() => _error = friendlyError(e, service: _label));
    } finally {
      _cancel = null;
      if (mounted) setState(() => _waiting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shared = widget.sharedApp;
    final steps = _shared && shared != null ? shared : widget.ownApp;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.l10n.connectService(_label), style: theme.textTheme.headlineSmall),
        const SizedBox(height: 16),
        if (_c.isConnected) ...[
          _Hint(
            icon: Icons.check_circle,
            color: Colors.green,
            text: _c.userName == null ? context.l10n.connectedContinue : context.l10n.connectedAsContinue(_c.userName!),
          ),
          const SizedBox(height: 16),
        ],
        if (shared != null) ...[
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: false, label: Text(context.l10n.ownDevApp), icon: const Icon(Icons.build_outlined)),
              ButtonSegment(value: true, label: Text(context.l10n.getClientId), icon: const Icon(Icons.group_outlined)),
            ],
            selected: {_shared},
            onSelectionChanged: (s) => setState(() => _shared = s.single),
          ),
          const SizedBox(height: 16),
        ],
        _Steps(
          steps: [
            for (final s in steps)
              s.copy == '{redirect}' ? GuideStep(s.text, copy: widget.redirectUri.toString(), image: s.image) : s,
          ],
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: _clientId,
                enabled: !_waiting,
                decoration: InputDecoration(
                  labelText: context.l10n.clientIdLabel(_label),
                  border: const OutlineInputBorder(),
                  errorText: _clientIdError,
                  errorMaxLines: 3,
                ),
                onSubmitted: (_) => _connect(),
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: _waiting
                  ? OutlinedButton(onPressed: () => _cancel?.complete(), child: Text(context.l10n.cancel))
                  : FilledButton.icon(
                      onPressed: _connect,
                      icon: const Icon(Icons.login),
                      label: Text(_c.isConnected ? context.l10n.reconnect : context.l10n.connectAndTest),
                    ),
            ),
          ],
        ),
        if (_waiting) ...[
          const SizedBox(height: 16),
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
          Text(
            context.l10n.browserLoginOpened(_label),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 16),
          _Hint(icon: Icons.error_outline, color: theme.colorScheme.error, text: _error!),
        ],
        if (widget.troubleshooting.isNotEmpty) ...[
          const SizedBox(height: 8),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(context.l10n.browserErrorQuestion),
            children: [
              for (final (message, help) in widget.troubleshooting)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(message, style: const TextStyle(fontFamily: 'monospace')),
                  subtitle: Text(help),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Letzte Seite: was ist eingerichtet, was wird importiert.
class _FinishPage extends StatefulWidget {
  const _FinishPage({super.key, required this.services});
  final AppServices services;

  @override
  State<_FinishPage> createState() => _FinishPageState();
}

class _FinishPageState extends State<_FinishPage> {
  late final Map<String, bool> _imports = {
    if (_s.tidal.isConnected) TidalImporter.jobType: true,
    if (_s.spotify.isConnected) SpotifyImporter.jobType: true,
    if (_s.lastfm.isConfigured && HistoryStore(_s.database).count(source: HistoryStore.lastfm) == 0)
      LastfmImporter.jobType: true,
  };

  AppServices get _s => widget.services;

  void startImports() {
    for (final e in _imports.entries) {
      if (e.value) _s.jobs.enqueue(e.key);
    }
  }

  Map<String, String> get _labels => {
        TidalImporter.jobType: context.l10n.importLibrary('Tidal'),
        SpotifyImporter.jobType: context.l10n.importLibrary('Spotify'),
        LastfmImporter.jobType: context.l10n.importLastfmHistory,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String state(bool ok, String yes) => ok ? yes : context.l10n.notSetUpLower;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.l10n.almostDone, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              for (final (name, ok, text) in [
                ('Tidal', _s.tidal.isConnected, context.l10n.connectedLower),
                ('Spotify', _s.spotify.isConnected, context.l10n.connectedLower),
                ('Last.fm', _s.lastfm.isConfigured, context.l10n.setUpDoneLower),
              ])
                ListTile(
                  leading: Icon(ok ? Icons.check_circle : Icons.remove_circle_outline,
                      color: ok ? Colors.green : theme.disabledColor),
                  title: Text(name),
                  subtitle: Text(state(ok, text)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_imports.isNotEmpty) ...[
          Text(context.l10n.firstImport, style: theme.textTheme.titleSmall),
          for (final type in _imports.keys)
            CheckboxListTile(
              value: _imports[type],
              onChanged: (v) => setState(() => _imports[type] = v!),
              title: Text(_labels[type]!),
            ),
          Text(context.l10n.importRunsInBackground),
          const SizedBox(height: 16),
        ],
        _Hint(
          icon: Icons.lightbulb_outline,
          text: context.l10n.afterImportHint,
        ),
      ],
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.steps});
  final List<GuideStep> steps;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, step) in steps.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: Text('${i + 1}', style: TextStyle(fontSize: 13, color: theme.colorScheme.onPrimaryContainer)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(padding: const EdgeInsets.only(top: 3), child: Text(step.text)),
                      if (step.link != null)
                        TextButton.icon(
                          style: TextButton.styleFrom(padding: EdgeInsets.zero),
                          onPressed: () => AppServices.openInBrowser(step.link!),
                          icon: const Icon(Icons.open_in_new, size: 16),
                          label: Text(step.linkLabel ?? step.link!.host),
                        ),
                      if (step.copy != null) _CopyField(value: step.copy!),
                      if (step.image != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Image.asset(
                            step.image!,
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _CopyField extends StatelessWidget {
  const _CopyField({required this.value});
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.only(left: 12),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(child: SelectableText(value, style: const TextStyle(fontFamily: 'monospace'))),
          IconButton(
            tooltip: context.l10n.copy,
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () async {
              final copied = context.l10n.copied;
              await Clipboard.setData(ClipboardData(text: value));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(copied)));
              }
            },
          ),
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.text, this.color});
  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color ?? theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Anleitungen. Screenshots: assets/setup/<dienst>_<n>.png (optional).

const _redirect = '{redirect}';

List<GuideStep> tidalGuide(AppLocalizations l) => [
      GuideStep(
        l.tidalStep1,
        link: Uri.parse('https://developer.tidal.com/dashboard'),
        linkLabel: l.openSite('developer.tidal.com'),
        image: 'assets/setup/tidal_1.png',
      ),
      GuideStep(l.tidalStep2, image: 'assets/setup/tidal_2.png'),
      GuideStep(l.tidalStep3, copy: _redirect, image: 'assets/setup/tidal_3.png'),
      GuideStep(l.tidalStep4, image: 'assets/setup/tidal_4.png'),
      GuideStep(l.tidalStep5, image: 'assets/setup/tidal_5.png'),
    ];

List<GuideStep> spotifyGuide(AppLocalizations l) => [
      GuideStep(
        l.spotifyStep1,
        link: Uri.parse('https://developer.spotify.com/dashboard'),
        linkLabel: l.openSite('developer.spotify.com'),
        image: 'assets/setup/spotify_1.png',
      ),
      GuideStep(l.spotifyStep2, image: 'assets/setup/spotify_2.png'),
      GuideStep(l.spotifyStep3, copy: _redirect, image: 'assets/setup/spotify_3.png'),
      GuideStep(l.spotifyStep4, image: 'assets/setup/spotify_4.png'),
      GuideStep(l.spotifyStep5, image: 'assets/setup/spotify_5.png'),
    ];

List<GuideStep> spotifySharedGuide(AppLocalizations l) => [
      GuideStep(l.spotifySharedStep1),
      GuideStep(l.spotifySharedStep2),
      GuideStep(l.spotifySharedStep3),
    ];

List<GuideStep> spotifyExportGuide(AppLocalizations l) => [
      GuideStep(
        l.spotifyExportStep1,
        link: Uri.parse('https://www.spotify.com/account/privacy/'),
        linkLabel: l.openPrivacySettings,
      ),
      GuideStep(l.spotifyExportStep2),
      GuideStep(l.spotifyExportStep3),
    ];

List<GuideStep> lastfmGuide(AppLocalizations l) => [
      GuideStep(
        l.lastfmStep1,
        link: Uri.parse('https://www.last.fm/api/account/create'),
        linkLabel: l.createApiKey,
      ),
      GuideStep(l.lastfmStep2),
    ];

/// Fehlermeldungen, die Spotify im Browser zeigt, und was zu tun ist.
/// Die Meldungen selbst bleiben englisch, so zeigt Spotify sie an.
List<(String, String)> spotifyTroubleshooting(AppLocalizations l) => [
      ('INVALID_CLIENT: Invalid redirect URI', l.troubleRedirect),
      ('INVALID_CLIENT: Invalid client', l.troubleClient),
      ('You are not registered for this app / User not registered', l.troubleNotRegistered),
    ];
