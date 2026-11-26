import 'dart:async';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/history/history_stats.dart';
import '../../core/history/history_store.dart';
import '../../core/jobs/job_queue.dart';
import '../../core/library/playlist_editor.dart';
import '../../services/lastfm/lastfm_api.dart';
import '../../services/lastfm/lastfm_importer.dart';
import '../../services/spotify/spotify_history_importer.dart';
import '../theme.dart';

/// Datei wählen und Spotify-Hörhistorie importieren (ZIP oder JSON).
Future<void> importSpotifyHistory(AppServices s) async {
  final files = await openFiles(acceptedTypeGroups: const [
    XTypeGroup(label: 'Spotify-Hörhistorie (ZIP oder JSON)', extensions: ['zip', 'json']),
  ]);
  if (files.isEmpty) return;
  s.jobs.enqueue(SpotifyHistoryImporter.jobType, {'paths': [for (final f in files) f.path]});
}

enum _Preset { weeks4, months6, months12, all, year }

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key, required this.services, this.onOpenSettings});

  final AppServices services;
  final VoidCallback? onOpenSettings;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  _Preset _preset = _Preset.months12;
  int? _year;
  int _tab = 0;
  StreamSubscription<JobUpdate>? _jobs;

  late HistoryStats _stats;
  bool _hasData = false;
  Map<String, int> _sources = const {};
  List<int> _years = const [];
  StatsSummary? _summary;
  List<TimelinePoint> _timeline = const [];
  List<TopEntry> _top = const [];

  AppServices get _s => widget.services;

  static const _historyJobs = {
    SpotifyHistoryImporter.jobType,
    LastfmImporter.jobType,
    LastfmDurationJob.jobType,
  };

  @override
  void initState() {
    super.initState();
    _reload();
    _jobs = _s.jobs.updates
        .where((u) => u.status == JobStatus.done && _historyJobs.contains(u.type))
        .listen((_) => _reload());
    _s.changes.addListener(_reload);
  }

  @override
  void dispose() {
    _jobs?.cancel();
    _s.changes.removeListener(_reload);
    super.dispose();
  }

  StatsRange get _range {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    return switch (_preset) {
      _Preset.weeks4 => StatsRange(from: DateTime(now.year, now.month, now.day - 27), to: tomorrow),
      _Preset.months6 => StatsRange(from: HistoryStats.bucketStart(DateTime(now.year, now.month - 6, now.day), TimeBucket.week), to: tomorrow),
      _Preset.months12 => StatsRange(from: DateTime(now.year, now.month - 11), to: DateTime(now.year, now.month + 1)),
      _Preset.all => const StatsRange.all(),
      _Preset.year => StatsRange(from: DateTime(_year!), to: DateTime(_year! + 1)),
    };
  }

  TimeBucket get _bucket => switch (_preset) {
        _Preset.weeks4 => TimeBucket.day,
        _Preset.months6 => TimeBucket.week,
        _Preset.all => _years.length > 6 ? TimeBucket.year : TimeBucket.month,
        _ => TimeBucket.month,
      };

  String get _rangeLabel => switch (_preset) {
        _Preset.weeks4 => 'letzte 4 Wochen',
        _Preset.months6 => 'letzte 6 Monate',
        _Preset.months12 => 'letzte 12 Monate',
        _Preset.all => 'gesamt',
        _Preset.year => '$_year',
      };

  void _reload() {
    if (!mounted) return;
    setState(() {
      _stats = HistoryStats.fromSettings(_s.database);
      _hasData = _stats.hasData;
      if (!_hasData) return;
      _sources = _stats.sources();
      _years = _stats.years();
      if (_preset == _Preset.year && !_years.contains(_year)) _preset = _Preset.months12;
      final range = _range;
      _summary = _stats.summary(range);
      _timeline = _stats.timeline(range, _bucket);
      _top = switch (_tab) {
        0 => _stats.topTracks(range),
        1 => _stats.topArtists(range),
        _ => _stats.topAlbums(range),
      };
    });
  }

  void _select(_Preset preset, [int? year]) {
    _preset = preset;
    _year = year;
    _reload();
  }

  void _setSetting(String key, String value) {
    _s.database.setMeta(key, value);
    _reload();
  }

  void _saveAsPlaylist() {
    final ids = <String>[];
    for (final e in _top) {
      if (e.trackId != null && !ids.contains(e.trackId)) ids.add(e.trackId!);
    }
    final messenger = ScaffoldMessenger.of(context);
    if (ids.isEmpty) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Keiner dieser Songs ist in der Bibliothek – nichts zu speichern.'),
      ));
      return;
    }
    final name = 'Top-Songs ($_rangeLabel)';
    final editor = PlaylistEditor(_s.database);
    editor.addTracks(editor.create(name), ids);
    _s.changes.notify();
    final skipped = _top.length - ids.length;
    messenger.showSnackBar(SnackBar(
      content: Text(
        'Playlist „$name“ mit ${ids.length} Songs angelegt'
        '${skipped > 0 ? ' ($skipped ohne Bibliothekseintrag übersprungen)' : ''}.',
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!_hasData) return _empty(theme);
    final summary = _summary!;
    final bucketLabel = switch (_bucket) {
      TimeBucket.day => 'Tag',
      TimeBucket.week => 'Woche',
      TimeBucket.month => 'Monat',
      TimeBucket.year => 'Jahr',
    };
    final hasLastfm = (_sources[HistoryStore.lastfm] ?? 0) > 0;
    final hasSpotify = (_sources[HistoryStore.spotify] ?? 0) > 0;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(child: isWideLayout(context) ? Text('Statistiken', style: theme.textTheme.headlineSmall) : const SizedBox()),
            PopupMenuButton<String>(
              tooltip: 'Einstellungen',
              icon: const Icon(Icons.tune),
              itemBuilder: (_) => [
                for (final s in const [10, 30, 60])
                  CheckedPopupMenuItem(
                    value: 'min:$s',
                    checked: _stats.minPlayMs == s * 1000,
                    child: Text('Spotify-Wiedergabe zählt ab $s s'),
                  ),
                if (hasLastfm && hasSpotify) ...[
                  const PopupMenuDivider(),
                  CheckedPopupMenuItem(
                    value: 'gaps',
                    checked: _stats.lastfmOnlyGaps,
                    child: const Text('Last.fm nur für Tage ohne Spotify-Daten'),
                  ),
                ],
                const PopupMenuDivider(),
                const PopupMenuItem(value: 'import', child: Text('Spotify-Hörhistorie importieren …')),
              ],
              onSelected: (v) {
                if (v.startsWith('min:')) {
                  _setSetting(HistoryStats.minPlayKey, '${int.parse(v.substring(4)) * 1000}');
                } else if (v == 'gaps') {
                  _setSetting(HistoryStats.onlyGapsKey, _stats.lastfmOnlyGaps ? '0' : '1');
                } else {
                  importSpotifyHistory(_s);
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (p, label) in const [
              (_Preset.weeks4, '4 Wochen'),
              (_Preset.months6, '6 Monate'),
              (_Preset.months12, '12 Monate'),
              (_Preset.all, 'Gesamt'),
            ])
              ChoiceChip(label: Text(label), selected: _preset == p, onSelected: (_) => _select(p)),
            for (final y in _years)
              ChoiceChip(
                label: Text('$y'),
                selected: _preset == _Preset.year && _year == y,
                onSelected: (_) => _select(_Preset.year, y),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _StatTile(label: 'Wiedergaben', value: formatCount(summary.plays)),
            _StatTile(label: 'Hörzeit', value: formatHours(summary.listenedMs)),
            _StatTile(label: 'Songs', value: formatCount(summary.songs)),
            _StatTile(label: 'Künstler', value: formatCount(summary.artists)),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Hörzeit je $bucketLabel', style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                SizedBox(
                  height: 200,
                  child: ListeningChart(points: _timeline, bucket: _bucket),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: SegmentedButton<int>(
                showSelectedIcon: isWideLayout(context),
                segments: const [
                  ButtonSegment(value: 0, label: Text('Songs')),
                  ButtonSegment(value: 1, label: Text('Künstler')),
                  ButtonSegment(value: 2, label: Text('Alben')),
                ],
                selected: {_tab},
                onSelectionChanged: (s) {
                  _tab = s.first;
                  _reload();
                },
              ),
            ),
            if (_tab == 0) ...[
              const SizedBox(width: 12),
              if (isWideLayout(context))
                OutlinedButton.icon(
                  onPressed: _top.isEmpty ? null : _saveAsPlaylist,
                  icon: const Icon(Icons.playlist_add),
                  label: const Text('Als Playlist speichern'),
                )
              else
                IconButton.outlined(
                  tooltip: 'Als Playlist speichern',
                  onPressed: _top.isEmpty ? null : _saveAsPlaylist,
                  icon: const Icon(Icons.playlist_add),
                ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Card(
          child: _top.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('Keine Wiedergaben in diesem Zeitraum.')),
                )
              : Column(
                  children: [
                    for (final (i, e) in _top.indexed)
                      ListTile(
                        dense: true,
                        leading: SizedBox(
                          width: 32,
                          child: Text('${i + 1}', textAlign: TextAlign.right, style: theme.textTheme.titleSmall),
                        ),
                        title: Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: e.subtitle == null
                            ? null
                            : Text(e.subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: Text(
                          '${formatCount(e.plays)}×  ·  ${formatHours(e.listenedMs)}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                  ],
                ),
        ),
        if (hasLastfm) ...[
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _s.openUrl(LastfmConfig.website),
              icon: const Icon(Icons.open_in_new, size: 16),
              label: const Text('Daten von Last.fm'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _empty(ThemeData theme) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.insights, size: 48, color: theme.colorScheme.primary),
              const SizedBox(height: 16),
              Text('Noch keine Hörhistorie', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              const Text(
                'Importiere deine Spotify-Hörhistorie (Datenexport „Erweiterte Streaming-Historie“, '
                'ZIP oder die JSON-Dateien) oder verbinde Last.fm für die Tidal-Historie.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: () => importSpotifyHistory(_s),
                    icon: const Icon(Icons.upload_file),
                    label: const Text('Spotify-Hörhistorie importieren'),
                  ),
                  if (widget.onOpenSettings != null)
                    OutlinedButton.icon(
                      onPressed: widget.onOpenSettings,
                      icon: const Icon(Icons.settings),
                      label: const Text('Last.fm einrichten'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String formatCount(int n) {
  final s = '$n';
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

String formatHours(int ms) {
  final minutes = ms ~/ 60000;
  if (minutes < 60) return '$minutes min';
  final hours = minutes / 60;
  return hours < 10 ? '${hours.toStringAsFixed(1).replaceAll('.', ',')} h' : '${formatCount(hours.round())} h';
}

const _months = ['Jan', 'Feb', 'Mär', 'Apr', 'Mai', 'Jun', 'Jul', 'Aug', 'Sep', 'Okt', 'Nov', 'Dez'];

String bucketLabel(DateTime d, TimeBucket bucket) => switch (bucket) {
      TimeBucket.day => '${d.day}.${d.month}.',
      TimeBucket.week => 'Woche ab ${d.day}.${d.month}.${d.year}',
      TimeBucket.month => '${_months[d.month - 1]} ${d.year}',
      TimeBucket.year => '${d.year}',
    };

String _axisLabel(DateTime d, TimeBucket bucket) => switch (bucket) {
      TimeBucket.day || TimeBucket.week => '${d.day}.${d.month}.',
      TimeBucket.month => d.month == 1 ? '${d.year}' : _months[d.month - 1],
      TimeBucket.year => '${d.year}',
    };

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 160,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 4),
              Text(value, style: theme.textTheme.headlineSmall?.copyWith(fontFeatures: Hub.tabular)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Säulendiagramm der Hörzeit (eine Reihe, eine Farbe), mit Hover-Anzeige.
class ListeningChart extends StatefulWidget {
  const ListeningChart({super.key, required this.points, required this.bucket});

  final List<TimelinePoint> points;
  final TimeBucket bucket;

  @override
  State<ListeningChart> createState() => _ListeningChartState();
}

class _ListeningChartState extends State<ListeningChart> {
  int? _hover;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final points = widget.points;
    if (points.isEmpty) return const Center(child: Text('Keine Daten'));
    final hover = _hover != null && _hover! < points.length ? points[_hover!] : null;

    return LayoutBuilder(builder: (context, c) {
      final layout = _ChartLayout(points, c.maxWidth, c.maxHeight);
      return MouseRegion(
        onHover: (e) => setState(() => _hover = layout.indexAt(e.localPosition.dx)),
        onExit: (_) => setState(() => _hover = null),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            CustomPaint(
              size: Size(c.maxWidth, c.maxHeight),
              painter: _ChartPainter(
                layout: layout,
                bucket: widget.bucket,
                hover: _hover,
                bar: theme.colorScheme.primary,
                grid: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                text: theme.textTheme.bodySmall!.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
            if (hover != null)
              Positioned(
                left: (layout.centerOf(_hover!) - 90).clamp(0, math.max(0, c.maxWidth - 180)).toDouble(),
                top: 0,
                child: IgnorePointer(
                  child: Material(
                    elevation: 2,
                    borderRadius: BorderRadius.circular(6),
                    color: theme.colorScheme.inverseSurface,
                    child: Container(
                      width: 180,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      child: DefaultTextStyle(
                        style: theme.textTheme.bodySmall!.copyWith(color: theme.colorScheme.onInverseSurface),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(bucketLabel(hover.start, widget.bucket),
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text('${formatHours(hover.listenedMs)} · ${formatCount(hover.plays)} Wiedergaben'),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }
}

class _ChartLayout {
  _ChartLayout(this.points, this.width, this.height)
      : maxMs = points.fold<int>(0, (m, p) => math.max(m, p.listenedMs));

  static const left = 44.0;
  static const bottom = 20.0;
  static const top = 8.0;

  final List<TimelinePoint> points;
  final double width;
  final double height;
  final int maxMs;

  double get plotWidth => math.max(1, width - left);
  double get slot => plotWidth / points.length;
  double centerOf(int i) => left + slot * (i + 0.5);

  int? indexAt(double x) {
    if (x < left) return null;
    final i = ((x - left) / slot).floor();
    return i >= 0 && i < points.length ? i : null;
  }

  /// Obergrenze der y-Achse in Stunden, auf eine runde Zahl.
  double get maxHours {
    final h = maxMs / 3600000;
    if (h <= 0) return 1;
    final step = math.pow(10, (math.log(h) / math.ln10).floor()).toDouble();
    for (final f in [1, 2, 2.5, 5, 10]) {
      if (h <= f * step) return f * step;
    }
    return 10 * step;
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.layout,
    required this.bucket,
    required this.hover,
    required this.bar,
    required this.grid,
    required this.text,
  });

  final _ChartLayout layout;
  final TimeBucket bucket;
  final int? hover;
  final Color bar;
  final Color grid;
  final TextStyle text;

  @override
  void paint(Canvas canvas, Size size) {
    const left = _ChartLayout.left, bottom = _ChartLayout.bottom, top = _ChartLayout.top;
    final plotH = size.height - bottom - top;
    final baseY = size.height - bottom;
    final maxH = layout.maxHours;

    void label(String s, Offset at, {bool alignRight = false, bool center = false}) {
      final tp = TextPainter(text: TextSpan(text: s, style: text), textDirection: TextDirection.ltr)..layout();
      final dx = alignRight ? at.dx - tp.width : (center ? at.dx - tp.width / 2 : at.dx);
      tp.paint(canvas, Offset(dx, at.dy - tp.height / 2));
    }

    // Rasterlinien: 0, ½, 1 × Maximum.
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final f in [0.0, 0.5, 1.0]) {
      final y = baseY - plotH * f;
      canvas.drawLine(Offset(left, y), Offset(size.width, y), gridPaint);
      final v = maxH * f;
      label(v == v.roundToDouble() ? '${v.round()} h' : '${v.toStringAsFixed(1).replaceAll('.', ',')} h',
          Offset(left - 6, y), alignRight: true);
    }

    // Säulen: höchstens 24 px breit, 2 px Abstand, oben 4 px gerundet.
    final slot = layout.slot;
    final w = math.min(24.0, math.max(1.0, slot - 2));
    final radius = Radius.circular(math.min(4, w / 2));
    for (var i = 0; i < layout.points.length; i++) {
      final ms = layout.points[i].listenedMs;
      if (ms <= 0) continue;
      final h = math.max(1.0, plotH * (ms / 3600000) / maxH);
      final x = layout.centerOf(i) - w / 2;
      final paint = Paint()..color = hover == null || hover == i ? bar : bar.withValues(alpha: 0.45);
      canvas.drawRRect(
        RRect.fromRectAndCorners(Rect.fromLTWH(x, baseY - h, w, h), topLeft: radius, topRight: radius),
        paint,
      );
    }

    // x-Beschriftung: so viele, wie ohne Überlappung passen.
    final n = layout.points.length;
    final every = math.max(1, (n * 56 / layout.plotWidth).ceil());
    for (var i = 0; i < n; i += every) {
      label(_axisLabel(layout.points[i].start, bucket), Offset(layout.centerOf(i), baseY + bottom / 2 + 2), center: true);
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.layout.points != layout.points || old.hover != hover || old.bar != bar || old.layout.width != layout.width;
}
