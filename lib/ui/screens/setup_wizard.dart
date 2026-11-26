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
        title: const Text('MusicHub einrichten'),
        automaticallyImplyLeading: false,
        actions: [
          if (page != _Page.finish)
            TextButton(onPressed: _close, child: const Text('Später einrichten')),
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
              Text('Schritt ${_index + 1} von ${pages.length}', style: theme.textTheme.labelMedium),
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
              if (_index > 0) OutlinedButton(onPressed: () => _go(-1), child: const Text('Zurück')),
              const Spacer(),
              if (page == _Page.finish)
                FilledButton.icon(onPressed: _finish, icon: const Icon(Icons.check), label: const Text('Fertig'))
              else
                FilledButton(
                  onPressed: page == _Page.choose && _sources.isEmpty ? null : () => _go(1),
                  child: Text(page == _Page.welcome ? 'Los geht’s' : 'Weiter'),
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
              ownApp: tidalGuide,
            ),
          ],
        _Page.spotifyApi => [
            _ServiceSetup(
              key: const ValueKey('spotify'),
              services: _s,
              connection: _s.spotify,
              redirectUri: SpotifyConfig.redirectUri,
              ownApp: spotifyGuide,
              sharedApp: spotifySharedGuide,
              troubleshooting: spotifyTroubleshooting,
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
      Text('Willkommen bei MusicHub', style: theme.textTheme.headlineMedium),
      const SizedBox(height: 16),
      const Text(
        'MusicHub holt deine Musik aus Spotify und Tidal an einen Ort. Dort kannst du sie sortieren, '
        'Playlists pflegen und sie wieder an Tidal (später auch Spotify) schicken. Dazu kommen Statistiken '
        'zu deiner Hörhistorie.',
      ),
      const SizedBox(height: 16),
      const _Hint(
        icon: Icons.info_outline,
        text: 'Spotify und Tidal lassen fremde Programme nur über eine eigene „Entwickler-App“ zu. '
            'Die legst du einmalig auf deren Webseiten an; das ist kostenlos und dauert je Dienst etwa 5 Minuten. '
            'Der Assistent zeigt dir jeden Schritt. Deine Daten bleiben auf diesem Computer.',
      ),
      const SizedBox(height: 16),
      const Text('Du kannst jeden Schritt überspringen und später unter „Einstellungen“ nachholen.'),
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
      Text('Welche Dienste nutzt du?', style: theme.textTheme.headlineSmall),
      const SizedBox(height: 8),
      const Text('Wähle alles, was du einrichten möchtest.'),
      const SizedBox(height: 8),
      Card(
        child: Column(
          children: [
            option(_Source.tidal, 'Tidal', 'Bibliothek importieren und Playlists zu Tidal synchronisieren.'),
            option(
              _Source.spotifyApi,
              'Spotify (Verbindung)',
              'Bibliothek direkt aus Spotify laden. Braucht eine Entwickler-App: entweder deine eigene '
                  '(mit Premium) oder die Client-ID von jemandem, der dich eingetragen hat.',
            ),
            option(
              _Source.spotifyExport,
              'Spotify (Datenexport)',
              'Ohne Premium: Bibliothek und Hörhistorie aus dem Datenexport von Spotify einlesen.',
            ),
            option(
              _Source.lastfm,
              'Last.fm',
              'Hörhistorie aus Last.fm-Scrobbles, z. B. für Tidal. Für Statistiken.',
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _spotifyExport() {
    final theme = Theme.of(context);
    return [
      Text('Spotify-Datenexport', style: theme.textTheme.headlineSmall),
      const SizedBox(height: 8),
      const Text(
        'Spotify gibt dir auf Anfrage eine Kopie deiner Daten. Damit kommen Lieblingssongs, Playlists und '
        'Hörhistorie ohne Entwickler-App und ohne Premium in MusicHub.',
      ),
      const SizedBox(height: 16),
      _Steps(steps: spotifyExportGuide),
      const SizedBox(height: 16),
      Text('Du hast die Dateien schon?', style: theme.textTheme.titleSmall),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: () async {
              final file = await openFile(acceptedTypeGroups: const [
                XTypeGroup(label: 'Spotify-Kontodaten (ZIP)', extensions: ['zip']),
              ]);
              if (file != null) _s.jobs.enqueue(SpotifyExportImporter.jobType, {'path': file.path});
            },
            icon: const Icon(Icons.folder_zip_outlined),
            label: const Text('Kontodaten importieren (ZIP)'),
          ),
          OutlinedButton.icon(
            onPressed: () => importSpotifyHistory(_s),
            icon: const Icon(Icons.history),
            label: const Text('Hörhistorie importieren (ZIP/JSON)'),
          ),
        ],
      ),
      const SizedBox(height: 8),
      const Text('Sonst: später unter Einstellungen → Spotify importieren, sobald die E-Mail von Spotify da ist.'),
    ];
  }

  List<Widget> _lastfm() {
    final theme = Theme.of(context);
    return [
      Text('Last.fm', style: theme.textTheme.headlineSmall),
      const SizedBox(height: 8),
      const Text(
        'Tidal gibt keine Hörhistorie heraus. Wenn Tidal zu Last.fm „scrobbelt“ (in der Tidal-App unter '
        'Einstellungen → Last.fm einschalten), holt MusicHub die Historie von dort.',
      ),
      const SizedBox(height: 16),
      _Steps(steps: lastfmGuide),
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
        Text('$_label verbinden', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 16),
        if (_c.isConnected) ...[
          _Hint(
            icon: Icons.check_circle,
            color: Colors.green,
            text: 'Verbunden${_c.userName == null ? '' : ' als ${_c.userName}'}. Weiter mit „Weiter“.',
          ),
          const SizedBox(height: 16),
        ],
        if (shared != null) ...[
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Eigene Entwickler-App'), icon: Icon(Icons.build_outlined)),
              ButtonSegment(value: true, label: Text('Client-ID bekommen'), icon: Icon(Icons.group_outlined)),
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
                  labelText: '$_label-Client-ID',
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
                  ? OutlinedButton(onPressed: () => _cancel?.complete(), child: const Text('Abbrechen'))
                  : FilledButton.icon(
                      onPressed: _connect,
                      icon: const Icon(Icons.login),
                      label: Text(_c.isConnected ? 'Neu verbinden' : 'Verbinden und testen'),
                    ),
            ),
          ],
        ),
        if (_waiting) ...[
          const SizedBox(height: 16),
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
          Text(
            'Im Browser hat sich die Anmeldung von $_label geöffnet. Melde dich an und bestätige den Zugriff. '
            'Danach geht es hier automatisch weiter.',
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
            title: const Text('Fehlermeldung im Browser?'),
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

  static const _labels = {
    TidalImporter.jobType: 'Tidal-Bibliothek importieren',
    SpotifyImporter.jobType: 'Spotify-Bibliothek importieren',
    LastfmImporter.jobType: 'Last.fm-Hörhistorie importieren',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String state(bool ok, String yes) => ok ? yes : 'nicht eingerichtet';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Fast fertig', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              for (final (name, ok, text) in [
                ('Tidal', _s.tidal.isConnected, 'verbunden'),
                ('Spotify', _s.spotify.isConnected, 'verbunden'),
                ('Last.fm', _s.lastfm.isConfigured, 'eingerichtet'),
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
          Text('Erster Import', style: theme.textTheme.titleSmall),
          for (final type in _imports.keys)
            CheckboxListTile(
              value: _imports[type],
              onChanged: (v) => setState(() => _imports[type] = v!),
              title: Text(_labels[type]!),
            ),
          const Text('Der Import läuft im Hintergrund, den Fortschritt siehst du unten im Fenster.'),
          const SizedBox(height: 16),
        ],
        const _Hint(
          icon: Icons.lightbulb_outline,
          text: 'Nach dem Import: In der „Prüfliste“ den Abgleich starten. Dann weiß MusicHub, welcher Spotify-Song '
              'zu welchem Tidal-Song gehört, und kann Playlists übertragen.',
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
            tooltip: 'Kopieren',
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: value));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kopiert')));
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

final tidalGuide = [
  GuideStep(
    'Öffne das Tidal-Developer-Portal und melde dich mit deinem Tidal-Konto an.',
    link: Uri.parse('https://developer.tidal.com/dashboard'),
    linkLabel: 'developer.tidal.com öffnen',
    image: 'assets/setup/tidal_1.png',
  ),
  const GuideStep('Lege eine neue App an („Create new app“). Der Name ist egal, z. B. „MusicHub“.',
      image: 'assets/setup/tidal_2.png'),
  const GuideStep('Trage in den Einstellungen der App diese Redirect-URI ein und speichere:',
      copy: _redirect, image: 'assets/setup/tidal_3.png'),
  const GuideStep(
    'Aktiviere die Berechtigungen (Scopes): user.read, collection.read, collection.write, '
    'playlists.read, playlists.write und search.read.',
    image: 'assets/setup/tidal_4.png',
  ),
  const GuideStep('Kopiere die „Client ID“ der App und füge sie unten ein.', image: 'assets/setup/tidal_5.png'),
];

final spotifyGuide = [
  GuideStep(
    'Öffne das Spotify-Developer-Dashboard und melde dich mit deinem Spotify-Konto an. '
    'Spotify verlangt dafür ein Premium-Abo.',
    link: Uri.parse('https://developer.spotify.com/dashboard'),
    linkLabel: 'developer.spotify.com öffnen',
    image: 'assets/setup/spotify_1.png',
  ),
  const GuideStep('Klicke auf „Create app“. Name und Beschreibung sind egal, z. B. „MusicHub“.',
      image: 'assets/setup/spotify_2.png'),
  const GuideStep('Trage bei „Redirect URIs“ genau diese Adresse ein und klicke auf „Add“:',
      copy: _redirect, image: 'assets/setup/spotify_3.png'),
  const GuideStep('Hake bei „Which API/SDKs“ die „Web API“ an, stimme den Bedingungen zu und klicke auf „Save“.',
      image: 'assets/setup/spotify_4.png'),
  const GuideStep('Öffne die App, dann „Settings“, kopiere die „Client ID“ und füge sie unten ein.',
      image: 'assets/setup/spotify_5.png'),
];

const spotifySharedGuide = [
  GuideStep(
    'Jemand mit Spotify Premium hat eine Entwickler-App und gibt dir die Client-ID. Gib dieser Person die '
    'E-Mail-Adresse deines Spotify-Kontos.',
  ),
  GuideStep(
    'Die Person trägt dich im Spotify-Developer-Dashboard unter „User Management“ ein (bis zu 5 Personen pro App).',
  ),
  GuideStep('Füge die Client-ID unten ein und verbinde dich mit deinem eigenen Spotify-Konto.'),
];

final spotifyExportGuide = [
  GuideStep(
    'Öffne auf spotify.com die Datenschutz-Einstellungen deines Kontos.',
    link: Uri.parse('https://www.spotify.com/account/privacy/'),
    linkLabel: 'Datenschutz-Einstellungen öffnen',
  ),
  const GuideStep(
    'Fordere unter „Deine Daten herunterladen“ die „Kontodaten“ an (Bibliothek und Playlists, kommt nach '
    'wenigen Tagen) und die „Erweiterte Streaming-Historie“ (Hörhistorie, kann bis zu 30 Tage dauern).',
  ),
  const GuideStep('Bestätige die E-Mail von Spotify. Sobald die Daten fertig sind, kommt eine weitere E-Mail mit '
      'dem Download (ZIP-Datei).'),
];

final lastfmGuide = [
  GuideStep(
    'Lege mit deinem Last.fm-Konto einen kostenlosen API-Key an. Bei „Callback URL“ nichts eintragen.',
    link: Uri.parse('https://www.last.fm/api/account/create'),
    linkLabel: 'API-Key anlegen',
  ),
  const GuideStep('Trage unten deinen Last.fm-Nutzernamen und den API-Key ein und klicke auf „Verbinden“.'),
];

/// Fehlermeldungen, die Spotify im Browser zeigt, und was zu tun ist.
const spotifyTroubleshooting = [
  (
    'INVALID_CLIENT: Invalid redirect URI',
    'Die Redirect-URI im Dashboard stimmt nicht genau. Kopiere sie mit dem Knopf oben, trage sie ein, klicke '
        'auf „Add“ und unten auf „Save“.',
  ),
  ('INVALID_CLIENT: Invalid client', 'Die Client-ID ist falsch. Kopiere sie noch einmal aus „Settings“.'),
  (
    'You are not registered for this app / User not registered',
    'Dein Spotify-Konto fehlt unter „User Management“ der Entwickler-App. Der App-Besitzer muss dich mit der '
        'E-Mail-Adresse deines Spotify-Kontos eintragen.',
  ),
];
