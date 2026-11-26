import 'sync_remote.dart';

/// `mirror`: Ziel = Hub. `append`: nur hinzufügen, nie entfernen.
enum SyncMode { mirror, append }

/// Eine Änderung, die direkt im Zieldienst gemacht wurde (LH-36).
class ExternalChange {
  const ExternalChange(this.trackId, this.delta);

  /// Track-ID im Dienst.
  final String trackId;

  /// > 0: so oft im Dienst hinzugefügt, < 0: entfernt.
  final int delta;

  bool get added => delta > 0;
}

/// Ein Schritt im Zieldienst. Reihenfolge der Ausführung: entfernen,
/// verschieben (von hinten nach vorn), hinzufügen.
sealed class SyncOp {
  const SyncOp();
}

class RemoveOp extends SyncOp {
  const RemoveOp(this.items);
  final List<RemoteItem> items;
}

class MoveOp extends SyncOp {
  const MoveOp(this.items, this.beforeItemId);
  final List<RemoteItem> items;
  final String beforeItemId;
}

class AddOp extends SyncOp {
  const AddOp(this.trackIds, this.beforeItemId);
  final List<String> trackIds;

  /// `null` = am Ende anhängen.
  final String? beforeItemId;
}

/// Ergebnis des Drei-Wege-Vergleichs Hub ↔ Dienst ↔ letzter Snapshot.
class SyncDiff {
  const SyncDiff({
    required this.desired,
    required this.added,
    required this.removed,
    required this.moved,
    required this.external,
    required this.ops,
  });

  /// Soll-Zustand im Dienst (Track-IDs in Reihenfolge).
  final List<String> desired;

  /// Neu im Dienst (Track-IDs, mit Wiederholungen).
  final List<String> added;

  /// Aus dem Dienst entfernt.
  final List<String> removed;

  /// Nur verschoben (ohne Einträge, die neu angelegt werden).
  final int moved;

  /// Externe Änderungen, über die entschieden werden muss.
  final List<ExternalChange> external;

  final List<SyncOp> ops;

  bool get isEmpty => ops.isEmpty;
}

/// Drei-Wege-Vergleich je Track-ID, mit Mehrfach-Einträgen als Anzahl.
///
/// Mit `h` = Anzahl im Hub, `r` = im Dienst, `s` = im letzten Snapshot:
/// - `r == s` (im Dienst unverändert) oder `h == r` → Ziel ist `h`.
/// - sonst wurde im Dienst geändert: externe Änderung. Mit [adoptExternal]
///   (Standard, Übernahme in den Hub) bleibt `r`, sonst gilt `h`.
///
/// Ohne Snapshot (erster Sync) gilt der Dienst als unverändert: der Hub
/// überschreibt ihn (die Vorschau weist darauf hin).
///
/// `append`: Ziel ist `max(h, r)`; im Dienst Entferntes wird nicht wieder
/// hinzugefügt und die Reihenfolge nicht angefasst.
SyncDiff diffPlaylist({
  required List<String> hub,
  required List<RemoteItem> remote,
  required List<String>? snapshot,
  SyncMode mode = SyncMode.mirror,
  bool Function(String trackId)? adoptExternal,
}) {
  final h = _count(hub);
  final r = _count(remote.map((i) => i.trackId));
  final s = snapshot == null ? r : _count(snapshot);
  final adopt = adoptExternal ?? (_) => true;

  final target = <String, int>{};
  final external = <ExternalChange>[];
  for (final id in {...h.keys, ...r.keys, ...s.keys}) {
    final hc = h[id] ?? 0, rc = r[id] ?? 0, sc = s[id] ?? 0;
    if (mode == SyncMode.append) {
      target[id] = rc < sc ? rc : (hc > rc ? hc : rc);
      continue;
    }
    if (rc == sc || hc == rc) {
      target[id] = hc;
    } else {
      external.add(ExternalChange(id, rc - sc));
      target[id] = adopt(id) ? rc : hc;
    }
  }

  // Soll-Reihenfolge: Hub-Reihenfolge, übernommene Zusätze an ihrer
  // Position im Dienst (hinter ihrem Vorgänger).
  final desired = <String>[];
  final used = <String, int>{};
  if (mode == SyncMode.append) {
    desired.addAll(remote.map((i) => i.trackId));
    for (final i in remote) {
      used[i.trackId] = (used[i.trackId] ?? 0) + 1;
    }
    for (final id in hub) {
      if ((used[id] ?? 0) < (target[id] ?? 0)) {
        desired.add(id);
        used[id] = (used[id] ?? 0) + 1;
      }
    }
  } else {
    for (final id in hub) {
      if ((used[id] ?? 0) < (target[id] ?? 0)) {
        desired.add(id);
        used[id] = (used[id] ?? 0) + 1;
      }
    }
    String? previous;
    final seen = <String, int>{};
    for (final i in remote) {
      final n = seen[i.trackId] = (seen[i.trackId] ?? 0) + 1;
      final need = target[i.trackId] ?? 0;
      if (n > (h[i.trackId] ?? 0) && (used[i.trackId] ?? 0) < need) {
        final at = previous == null ? 0 : _indexAfter(desired, previous);
        desired.insert(at, i.trackId);
        used[i.trackId] = (used[i.trackId] ?? 0) + 1;
      }
      previous = i.trackId;
    }
  }

  return _plan(desired, remote, external, reorder: mode == SyncMode.mirror);
}

int _indexAfter(List<String> list, String id) {
  final i = list.lastIndexOf(id);
  return i < 0 ? list.length : i + 1;
}

/// Berechnet die Schritte vom Ist-Zustand [remote] zum Soll [desired].
SyncDiff _plan(List<String> desired, List<RemoteItem> remote, List<ExternalChange> external, {required bool reorder}) {
  // k-tes Vorkommen im Dienst ↔ k-tes Vorkommen im Soll.
  final slots = <String, List<int>>{};
  for (var i = 0; i < desired.length; i++) {
    slots.putIfAbsent(desired[i], () => []).add(i);
  }
  final taken = <String, int>{};
  final removed = <RemoteItem>[];
  final kept = <(RemoteItem, int)>[]; // Eintrag, Soll-Position
  for (final item in remote) {
    final n = taken[item.trackId] ?? 0;
    final positions = slots[item.trackId] ?? const [];
    if (n < positions.length) {
      kept.add((item, positions[n]));
      taken[item.trackId] = n + 1;
    } else {
      removed.add(item);
    }
  }

  // Stabil bleiben die Einträge der längsten aufsteigenden Teilfolge.
  final stable = reorder ? _lis([for (final k in kept) k.$2]) : {for (var i = 0; i < kept.length; i++) i};
  final placed = List<RemoteItem?>.filled(desired.length, null); // vorhandene Einträge im Soll
  final moving = List<bool>.filled(desired.length, false);
  for (var i = 0; i < kept.length; i++) {
    placed[kept[i].$2] = kept[i].$1;
    if (!stable.contains(i)) moving[kept[i].$2] = true;
  }

  // Verschieben ohne Anker (ganz am Ende) geht nicht: diese Einträge werden
  // entfernt und neu angehängt.
  var tail = desired.length;
  while (tail > 0 && (placed[tail - 1] == null || moving[tail - 1])) {
    tail--;
  }
  for (var i = tail; i < desired.length; i++) {
    if (moving[i]) {
      removed.add(placed[i]!);
      placed[i] = null;
      moving[i] = false;
    }
  }

  final ops = <SyncOp>[];
  if (removed.isNotEmpty) ops.add(RemoveOp(removed));

  // Verschieben von hinten nach vorn, Anker = nächster vorhandener Eintrag.
  var moved = 0;
  String? anchor;
  final group = <RemoteItem>[];
  void flushMove() {
    if (group.isNotEmpty) {
      ops.add(MoveOp(group.reversed.toList(), anchor!));
      moved += group.length;
      group.clear();
    }
  }

  for (var i = desired.length - 1; i >= 0; i--) {
    final item = placed[i];
    if (item == null) continue;
    if (moving[i]) {
      group.add(item);
    } else {
      flushMove();
      anchor = item.itemId ?? item.trackId;
    }
  }
  flushMove();

  // Hinzufügen: zusammenhängende neue Einträge vor den nächsten vorhandenen.
  final added = <String>[];
  for (var i = 0; i < desired.length;) {
    if (placed[i] != null) {
      i++;
      continue;
    }
    final start = i;
    while (i < desired.length && placed[i] == null) {
      i++;
    }
    final ids = desired.sublist(start, i);
    final next = i < desired.length ? placed[i]! : null;
    ops.add(AddOp(ids, next == null ? null : (next.itemId ?? next.trackId)));
    added.addAll(ids);
  }

  // „Entfernt“ und „neu“ ohne die nur neu angehängten Einträge vom Ende.
  final readded = _count(added);
  final realRemoved = <String>[];
  for (final item in removed) {
    final n = readded[item.trackId] ?? 0;
    if (n > 0) {
      readded[item.trackId] = n - 1;
    } else {
      realRemoved.add(item.trackId);
    }
  }
  final removedCounts = _count(removed.map((i) => i.trackId));
  final realAdded = <String>[];
  for (final id in added) {
    final n = removedCounts[id] ?? 0;
    if (n > 0) {
      removedCounts[id] = n - 1;
      moved++;
    } else {
      realAdded.add(id);
    }
  }

  return SyncDiff(
    desired: desired,
    added: realAdded,
    removed: realRemoved,
    moved: moved,
    external: external,
    ops: ops,
  );
}

/// Indizes einer längsten streng aufsteigenden Teilfolge (O(n log n)).
Set<int> _lis(List<int> values) {
  final tails = <int>[]; // Index des kleinsten Endwerts je Länge
  final prev = List<int>.filled(values.length, -1);
  for (var i = 0; i < values.length; i++) {
    var lo = 0, hi = tails.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (values[tails[mid]] < values[i]) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    if (lo > 0) prev[i] = tails[lo - 1];
    if (lo == tails.length) {
      tails.add(i);
    } else {
      tails[lo] = i;
    }
  }
  final result = <int>{};
  for (var i = tails.isEmpty ? -1 : tails.last; i >= 0; i = prev[i]) {
    result.add(i);
  }
  return result;
}

Map<String, int> _count(Iterable<String> ids) {
  final m = <String, int>{};
  for (final id in ids) {
    m[id] = (m[id] ?? 0) + 1;
  }
  return m;
}

/// Wendet [ops] auf eine Liste an (für Tests und als Gegenprobe).
List<String> simulate(List<RemoteItem> remote, List<SyncOp> ops, {String Function(String trackId)? newItemId}) {
  final list = [...remote];
  var counter = 0;
  String key(RemoteItem i) => i.itemId ?? i.trackId;
  for (final op in ops) {
    switch (op) {
      case RemoveOp(:final items):
        final gone = {for (final i in items) key(i)};
        list.removeWhere((i) => gone.contains(key(i)));
      case MoveOp(:final items, :final beforeItemId):
        final moving = {for (final i in items) key(i)};
        list.removeWhere((i) => moving.contains(key(i)));
        list.insertAll(list.indexWhere((i) => key(i) == beforeItemId), items);
      case AddOp(:final trackIds, :final beforeItemId):
        final fresh = [for (final t in trackIds) RemoteItem(t, newItemId?.call(t) ?? 'new${counter++}')];
        if (beforeItemId == null) {
          list.addAll(fresh);
        } else {
          list.insertAll(list.indexWhere((i) => key(i) == beforeItemId), fresh);
        }
    }
  }
  return [for (final i in list) i.trackId];
}
