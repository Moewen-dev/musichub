import 'dart:async';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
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
import '../../l10n/l10n.dart';

/// Datei wählen und Spotify-Hörhistorie importieren (ZIP oder JSON).
Future<void> importSpotifyHistory(AppServices s) async {
  final files = await openFiles(acceptedTypeGroups: [
    XTypeGroup(label: L10n.current.spotifyHistoryFiles, extensions: const ['zip', 'json']),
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
        _Preset.weeks4 => context.l10n.rangeLast4Weeks,
        _Preset.months6 => context.l10n.rangeLast6Months,
        _Preset.months12 => context.l10n.rangeLast12Months,
        _Preset.all => context.l10n.rangeAllTime,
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
      messenger.showSnackBar(SnackBar(
        content: Text(context.l10n.noneInLibrary),
      ));
      return;
    }
    final name = context.l10n.topSongsPlaylistName(_rangeLabel);
    final editor = PlaylistEditor(_s.database);
    editor.addTracks(editor.create(name), ids);
    _s.changes.notify();
    final skipped = _top.length - ids.length;
    messenger.showSnackBar(SnackBar(
      content: Text(
        skipped > 0 ? context.l10n.playlistCreatedSkipped(name, ids.length, skipped) : context.l10n.playlistCreated(name, ids.length),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!_hasData) return _empty(theme);
    final summary = _summary!;
    final bucketLabel = switch (_bucket) {
      TimeBucket.day => context.l10n.bucketDay,
      TimeBucket.week => context.l10n.bucketWeek,
      TimeBucket.month => context.l10n.bucketMonth,
      TimeBucket.year => context.l10n.bucketYear,
    };
    final hasLastfm = (_sources[HistoryStore.lastfm] ?? 0) > 0;
    final hasSpotify = (_sources[HistoryStore.spotify] ?? 0) > 0;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(child: isWideLayout(context) ? Text(context.l10n.navStats, style: theme.textTheme.headlineSmall) : const SizedBox()),
            PopupMenuButton<String>(
              tooltip: context.l10n.navSettings,
              icon: const Icon(Icons.tune),
              itemBuilder: (_) => [
                for (final s in const [10, 30, 60])
                  CheckedPopupMenuItem(
                    value: 'min:$s',
                    checked: _stats.minPlayMs == s * 1000,
                    child: Text(context.l10n.minPlaySeconds(s)),
                  ),
                if (hasLastfm && hasSpotify) ...[
                  const PopupMenuDivider(),
                  CheckedPopupMenuItem(
                    value: 'gaps',
                    checked: _stats.lastfmOnlyGaps,
                    child: Text(context.l10n.lastfmOnlyGapDays),
                  ),
                ],
                const PopupMenuDivider(),
                PopupMenuItem(value: 'import', child: Text(context.l10n.importSpotifyHistoryEllipsis)),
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
            for (final (p, label) in [
              (_Preset.weeks4, context.l10n.preset4Weeks),
              (_Preset.months6, context.l10n.preset6Months),
              (_Preset.months12, context.l10n.preset12Months),
              (_Preset.all, context.l10n.presetAll),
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
            _StatTile(label: context.l10n.statPlays, value: formatCount(summary.plays)),
            _StatTile(label: context.l10n.statListeningTime, value: formatHours(summary.listenedMs)),
            _StatTile(label: context.l10n.statSongs, value: formatCount(summary.songs)),
            _StatTile(label: context.l10n.statArtists, value: formatCount(summary.artists)),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.l10n.listeningTimePer(bucketLabel), style: theme.textTheme.titleSmall),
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
                segments: [
                  ButtonSegment(value: 0, label: Text(context.l10n.statSongs)),
                  ButtonSegment(value: 1, label: Text(context.l10n.statArtists)),
                  ButtonSegment(value: 2, label: Text(context.l10n.statAlbums)),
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
                  label: Text(context.l10n.saveAsPlaylist),
                )
              else
                IconButton.outlined(
                  tooltip: context.l10n.saveAsPlaylist,
                  onPressed: _top.isEmpty ? null : _saveAsPlaylist,
                  icon: const Icon(Icons.playlist_add),
                ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Card(
          child: _top.isEmpty
              ? Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text(context.l10n.noPlaysInRange)),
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
              label: Text(context.l10n.dataFromLastfm),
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
              Text(context.l10n.noHistoryYet, style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                context.l10n.noHistoryHint,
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
                    label: Text(context.l10n.importSpotifyHistory),
                  ),
                  if (widget.onOpenSettings != null)
                    OutlinedButton.icon(
                      onPressed: widget.onOpenSettings,
                      icon: const Icon(Icons.settings),
                      label: Text(context.l10n.setUpLastfm),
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

// Zahlen und Daten im Format der Oberflächensprache (1.234 / 1,234; 3,0 / 3.0).
String get _locale => L10n.current.localeName;

String formatCount(int n) => NumberFormat.decimalPattern(_locale).format(n);

String _oneDecimal(double v) => NumberFormat('0.0', _locale).format(v);

String formatHours(int ms) {
  final minutes = ms ~/ 60000;
  if (minutes < 60) return '$minutes min';
  final hours = minutes / 60;
  return hours < 10 ? '${_oneDecimal(hours)} h' : '${formatCount(hours.round())} h';
}

String bucketLabel(DateTime d, TimeBucket bucket) => switch (bucket) {
      TimeBucket.day => DateFormat.Md(_locale).format(d),
      TimeBucket.week => L10n.current.weekFrom(DateFormat.yMd(_locale).format(d)),
      TimeBucket.month => DateFormat.yMMM(_locale).format(d),
      TimeBucket.year => '${d.year}',
    };

String _axisLabel(DateTime d, TimeBucket bucket) => switch (bucket) {
      TimeBucket.day || TimeBucket.week => DateFormat.Md(_locale).format(d),
      TimeBucket.month => d.month == 1 ? '${d.year}' : DateFormat.MMM(_locale).format(d),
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
    if (points.isEmpty) return Center(child: Text(context.l10n.noData));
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
                            Text('${formatHours(hover.listenedMs)} · ${context.l10n.playsCount(formatCount(hover.plays))}'),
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
      label(v == v.roundToDouble() ? '${v.round()} h' : '${_oneDecimal(v)} h',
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
