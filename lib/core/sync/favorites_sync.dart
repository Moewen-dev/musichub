import '../db/app_database.dart';
import '../library/library_writer.dart';
import '../log/app_logger.dart';
import '../matching/match_store.dart';
import '../model/remote.dart';
import 'sync_remote.dart';

class FavoriteCandidate {
  const FavoriteCandidate(this.trackId, this.remoteTrackId, this.savedAt);
  final String trackId;
  final String remoteTrackId;
  final DateTime savedAt;
}

class FavoritesPreview {
  const FavoritesPreview(this.toAdd, this.unresolved);

  /// Älteste zuerst, damit die Reihenfolge im Dienst stimmt.
  final List<FavoriteCandidate> toAdd;

  /// Eigene Track-IDs ohne Zuordnung zum Zieldienst.
  final List<String> unresolved;
}

/// Überträgt Lieblingssongs aus anderen Diensten in den Zieldienst (LH-35).
/// Es wird nur hinzugefügt, nie entfernt.
class FavoritesSync {
  FavoritesSync({required this.db, required this.remote, this.beforeSync, AppLogger? logger, DateTime Function()? now})
      : _matches = MatchStore(db, now: now),
        _writer = LibraryWriter(db, now: now),
        _logger = logger ?? AppLogger.silent;

  final AppDatabase db;
  final SyncRemote remote;
  final void Function()? beforeSync;
  final MatchStore _matches;
  final LibraryWriter _writer;
  final AppLogger _logger;

  Future<FavoritesPreview> preview() async {
    final service = remote.service;
    final rows = db.raw.select(
      "SELECT entity_id, min(saved_at) AS saved FROM library_item WHERE entity_type = 'track' "
      'AND deleted_at IS NULL AND service != ? AND entity_id NOT IN '
      "(SELECT entity_id FROM library_item WHERE entity_type = 'track' AND service = ? AND deleted_at IS NULL) "
      'GROUP BY entity_id ORDER BY saved, entity_id',
      [service, service],
    );
    final already = await remote.favoriteTrackIds();
    final toAdd = <FavoriteCandidate>[], unresolved = <String>[];
    final seen = <String>{};
    for (final r in rows) {
      final trackId = r['entity_id'] as String;
      final remoteId = _matches.resolve(trackId, service);
      if (remoteId == null) {
        unresolved.add(trackId);
      } else if (!already.contains(remoteId) && seen.add(remoteId)) {
        toAdd.add(FavoriteCandidate(trackId, remoteId, DateTime.fromMillisecondsSinceEpoch(r['saved'] as int)));
      }
    }
    return FavoritesPreview(toAdd, unresolved);
  }

  Future<int> run(FavoritesPreview preview) async {
    if (preview.toAdd.isEmpty) return 0;
    beforeSync?.call();
    await remote.addFavoriteTracks([for (final c in preview.toAdd) RemoteEntry(c.remoteTrackId, c.savedAt)]);
    db.transaction(() {
      for (final c in preview.toAdd) {
        _writer.markSaved(remote.service, 'track', c.trackId, c.savedAt);
      }
    });
    _logger.info('sync', '${preview.toAdd.length} Lieblingssong(s) nach ${remote.service} übertragen');
    return preview.toAdd.length;
  }
}
