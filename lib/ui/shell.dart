import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';

import '../app/app_services.dart';
import '../app/update_check.dart';
import 'screens/library_screen.dart';
import 'screens/placeholder_screen.dart';
import 'screens/playlists_screen.dart';
import 'screens/review_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/setup_wizard.dart';
import 'screens/stats_screen.dart';
import 'widgets/job_banner.dart';
import 'widgets/track_actions.dart';

/// Ab dieser Breite: Desktop-Layout mit Seitenleiste, darunter Menü.
const double kWideLayoutBreakpoint = 840;

class _Destination {
  const _Destination(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const _destinations = [
  _Destination('Bibliothek', Icons.library_music_outlined, Icons.library_music),
  _Destination('Playlists', Icons.queue_music_outlined, Icons.queue_music),
  _Destination('Prüfliste', Icons.fact_check_outlined, Icons.fact_check),
  _Destination('Sync', Icons.sync_outlined, Icons.sync),
  _Destination('Statistiken', Icons.insights_outlined, Icons.insights),
  _Destination('Einstellungen', Icons.settings_outlined, Icons.settings),
];

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.services});

  final AppServices services;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  UpdateInfo? _update;

  @override
  void initState() {
    super.initState();
    final s = widget.services;
    s.markSetupDoneIfConfigured();
    if (s.needsSetup) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showSetupWizard(context, s);
      });
    }
    s.updateChecker?.check().then((info) {
      if (mounted && info != null) setState(() => _update = info);
    });
  }

  /// Hinweis auf eine neue Version über dem Seiteninhalt.
  Widget _withUpdateBanner(Widget page) {
    final update = _update;
    if (update == null) return page;
    return Column(
      children: [
        MaterialBanner(
          leading: const Icon(Icons.system_update_alt),
          content: Text(
            'MusicHub ${update.version} ist verfügbar.${update.notes == null ? '' : '\n${update.notes}'}',
          ),
          actions: [
            TextButton(
              onPressed: () {
                widget.services.updateChecker?.dismiss(update);
                setState(() => _update = null);
              },
              child: const Text('Später'),
            ),
            FilledButton(
              onPressed: () => widget.services.openUrl(update.url),
              child: const Text('Herunterladen'),
            ),
          ],
        ),
        Expanded(child: page),
      ],
    );
  }

  Widget _page() {
    switch (_index) {
      case 0:
        return LibraryScreen(
          services: widget.services,
          onOpenSettings: () => _select(_destinations.length - 1),
        );
      case 1:
        return PlaylistsScreen(services: widget.services);
      case 2:
        return ReviewScreen(services: widget.services);
      case 3:
        return const PlaceholderScreen(
          title: 'Sync',
          icon: Icons.sync,
          text: 'Playlists an Tidal und Spotify ausspielen (M6).',
        );
      case 4:
        return StatsScreen(
          services: widget.services,
          onOpenSettings: () => _select(_destinations.length - 1),
        );
      default:
        return SettingsScreen(services: widget.services);
    }
  }

  void _select(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= kWideLayoutBreakpoint;
    // Strg+Z: letzte Bearbeitung rückgängig (Textfelder behandeln es selbst).
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () =>
            undoLastAction(context, widget.services),
      },
      child: Focus(
        autofocus: true,
        child: wide ? _buildWide(context) : _buildNarrow(context),
      ),
    );
  }

  Widget _buildWide(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: _index,
            onDestinationSelected: _select,
            extended: MediaQuery.sizeOf(context).width >= 1200,
            labelType: MediaQuery.sizeOf(context).width >= 1200
                ? NavigationRailLabelType.none
                : NavigationRailLabelType.all,
            leading: const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Icon(Icons.hub, size: 32),
            ),
            destinations: [
              for (final d in _destinations)
                NavigationRailDestination(
                  icon: Icon(d.icon),
                  selectedIcon: Icon(d.selectedIcon),
                  label: Text(d.label),
                ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: _withUpdateBanner(_page())),
        ],
      ),
      bottomNavigationBar: JobBanner(jobs: widget.services.jobs),
    );
  }

  Widget _buildNarrow(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_destinations[_index].label)),
      drawer: NavigationDrawer(
        selectedIndex: _index,
        onDestinationSelected: (i) {
          _select(i);
          Navigator.of(context).pop();
        },
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(28, 24, 16, 16),
            child: Text('MusicHub', style: TextStyle(fontSize: 20)),
          ),
          for (final d in _destinations)
            NavigationDrawerDestination(
              icon: Icon(d.icon),
              selectedIcon: Icon(d.selectedIcon),
              label: Text(d.label),
            ),
        ],
      ),
      body: _withUpdateBanner(_page()),
      bottomNavigationBar: JobBanner(jobs: widget.services.jobs),
    );
  }
}
