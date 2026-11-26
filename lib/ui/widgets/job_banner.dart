import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/jobs/job_queue.dart';

/// Lesbare Namen der Job-Typen.
String jobLabel(String type) => switch (type) {
      'spotify.import' => 'Spotify-Import',
      'spotify.export_import' => 'Import Spotify-Datenexport',
      _ => type,
    };

/// Zeigt laufende Jobs mit Fortschritt und meldet Ergebnisse per SnackBar.
class JobBanner extends StatefulWidget {
  const JobBanner({super.key, required this.jobs});

  final JobQueue jobs;

  @override
  State<JobBanner> createState() => _JobBannerState();
}

class _JobBannerState extends State<JobBanner> {
  final _active = <String, JobUpdate>{};
  StreamSubscription<JobUpdate>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.jobs.updates.listen(_onUpdate);
  }

  void _onUpdate(JobUpdate u) {
    if (!mounted) return;
    final finished = u.status == JobStatus.done ||
        u.status == JobStatus.failed ||
        u.status == JobStatus.cancelled;
    setState(() {
      if (finished) {
        _active.remove(u.id);
      } else {
        // Statustext behalten, wenn ein Update keinen neuen mitbringt.
        final previous = _active[u.id];
        _active[u.id] = u.message == null && previous != null
            ? JobUpdate(id: u.id, type: u.type, status: u.status, progress: u.progress, message: previous.message)
            : u;
      }
    });
    if (finished) {
      final text = switch (u.status) {
        JobStatus.done => '${jobLabel(u.type)} abgeschlossen',
        JobStatus.cancelled => '${jobLabel(u.type)} abgebrochen',
        _ => '${jobLabel(u.type)} fehlgeschlagen: ${u.error ?? 'unbekannter Fehler'}',
      };
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
        content: Text(text),
        duration: Duration(seconds: u.status == JobStatus.failed ? 10 : 4),
      ));
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_active.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final job in _active.values)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            job.message ?? jobLabel(job.type),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 6),
                          LinearProgressIndicator(
                            value: job.status == JobStatus.queued ? null : job.progress,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Abbrechen',
                      icon: const Icon(Icons.close),
                      onPressed: () => widget.jobs.cancel(job.id),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
