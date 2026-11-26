import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';

import '../app/app_services.dart';
import '../app/update_check.dart';
import '../core/jobs/job_queue.dart';
import '../core/matching/match_store.dart';
import 'screens/library_screen.dart';
import 'screens/playlists_screen.dart';
import 'screens/review_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/setup_wizard.dart';
import 'screens/stats_screen.dart';
import 'screens/sync_screen.dart';
import 'theme.dart';
import 'widgets/job_banner.dart';
import 'widgets/track_actions.dart';

/// Ab dieser Breite: Desktop-Layout mit Seitenleiste, darunter Menü.
const double kWideLayoutBreakpoint = 840;

/// Ab dieser Breite: Seitenleiste mit ausgeschriebenen Bereichen.
const double kExtendedRailBreakpoint = 1200;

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

const _reviewIndex = 2;

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.services});

  final AppServices services;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  UpdateInfo? _update;

  /// Unsichere Zuordnungen – als Zahl an der Prüfliste.
  int _toReview = 0;
  late final MatchStore _matches = MatchStore(widget.services.database);
  StreamSubscription<JobUpdate>? _jobs;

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
    _countReview();
    _jobs = s.jobs.updates.where((u) => u.status == JobStatus.done).listen((_) => _countReview());
    s.changes.addListener(_countReview);
  }

  @override
  void dispose() {
    _jobs?.cancel();
    widget.services.changes.removeListener(_countReview);
    super.dispose();
  }

  void _countReview() {
    if (!mounted) return;
    var n = 0;
    for (final s in const ['tidal', 'spotify']) {
      n += _matches.stats(s).review;
    }
    if (n != _toReview) setState(() => _toReview = n);
  }

  Widget _icon(int i, IconData icon) {
    final child = Icon(icon);
    if (i != _reviewIndex || _toReview == 0) return child;
    return Badge(
      label: Text(_toReview > 99 ? '99+' : '$_toReview'),
      child: child,
    );
  }

  /// Hinweis auf eine neue Version über dem Seiteninhalt.
  Widget _withUpdateBanner(Widget page) {
    final update = _update;
    if (update == null) return page;
    return Column(
      children: [
        MaterialBanner(
          leading: const Icon(Icons.system_update_alt, color: Hub.amber),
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
        return SyncScreen(services: widget.services, onOpenPlaylists: () => _select(1));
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
    final extended = MediaQuery.sizeOf(context).width >= kExtendedRailBreakpoint;
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: _index,
            onDestinationSelected: _select,
            extended: extended,
            minExtendedWidth: 220,
            labelType: extended ? NavigationRailLabelType.none : NavigationRailLabelType.all,
            leading: Padding(
              padding: const EdgeInsets.fromLTRB(0, 20, 0, 20),
              child: _Wordmark(compact: !extended),
            ),
            destinations: [
              for (final (i, d) in _destinations.indexed)
                NavigationRailDestination(
                  icon: _icon(i, d.icon),
                  selectedIcon: _icon(i, d.selectedIcon),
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
            child: _Wordmark(compact: false),
          ),
          for (final (i, d) in _destinations.indexed)
            NavigationDrawerDestination(
              icon: _icon(i, d.icon),
              selectedIcon: _icon(i, d.selectedIcon),
              label: Text(d.label),
            ),
        ],
      ),
      body: _withUpdateBanner(_page()),
      bottomNavigationBar: JobBanner(jobs: widget.services.jobs),
    );
  }
}

/// Zeichen der App: drei Pegelbalken in Bernstein, daneben der Name.
class _Wordmark extends StatelessWidget {
  const _Wordmark({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    const mark = _LevelMark();
    if (compact) return mark;
    return SizedBox(
      width: 188,
      child: Row(
        children: [
          const SizedBox(width: 12),
          mark,
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              'MusicHub',
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(letterSpacing: -0.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _LevelMark extends StatelessWidget {
  const _LevelMark();

  @override
  Widget build(BuildContext context) {
    Widget bar(double h, double opacity) => Container(
          width: 5,
          height: h,
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          decoration: BoxDecoration(
            color: Hub.amber.withValues(alpha: opacity),
            borderRadius: BorderRadius.circular(2),
          ),
        );
    return SizedBox(
      height: 26,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [bar(14, 0.55), bar(26, 1), bar(19, 0.8)],
      ),
    );
  }
}
