import 'dart:math';

import '../model/remote.dart';
import 'normalize.dart';
import 'similarity.dart';

/// Ein Song, wie er verglichen wird (eigener Track oder Kandidat aus einem
/// Dienst). Die normalisierten Formen werden einmal berechnet.
class MatchInput {
  MatchInput({
    required this.title,
    this.version,
    required this.artists,
    this.durationMs,
    this.album,
    this.isrc,
  })  : normTitle = normalizeTitle(title, version),
        normArtists = [for (final a in artists) normalizeArtist(a)],
        normAlbum = album == null ? null : normalizeAlbum(album);

  factory MatchInput.fromRemote(RemoteTrack t) => MatchInput(
        title: t.title,
        version: t.version,
        artists: [for (final a in t.artists) a.name],
        durationMs: t.durationMs,
        album: t.album?.title,
        isrc: t.isrc,
      );

  final String title;
  final String? version;
  final List<String> artists;
  final int? durationMs;
  final String? album;
  final String? isrc;

  final NormalizedTitle normTitle;
  final List<String> normArtists;
  final String? normAlbum;

  /// Titel mit Fassung für die Anzeige.
  String get displayTitle => version == null || version!.isEmpty ? title : '$title ($version)';
}

/// Einzelwerte eines Vergleichs, für Tests und die Prüfliste.
class MatchScore {
  const MatchScore({
    required this.total,
    required this.title,
    required this.artist,
    this.duration,
    this.album,
    this.penalty = 0,
    this.isrcMatch = false,
  });

  final double total;
  final double title;
  final double artist;
  final double? duration;
  final double? album;
  final double penalty;
  final bool isrcMatch;

  @override
  String toString() => 'MatchScore(${total.toStringAsFixed(3)}: titel ${title.toStringAsFixed(2)}, '
      'künstler ${artist.toStringAsFixed(2)}, dauer ${duration?.toStringAsFixed(2)}, '
      'album ${album?.toStringAsFixed(2)}, abzug $penalty${isrcMatch ? ', ISRC' : ''})';
}

enum MatchDecision { auto, review, none }

/// Gewichteter Vergleich zweier Songs (Pflichtenheft Kap. 5).
abstract final class MatchScorer {
  static const titleWeight = 0.45;
  static const artistWeight = 0.35;
  static const durationWeight = 0.15;
  static const albumWeight = 0.05;

  /// Abzug je abweichender Fassung (Live, Remix …).
  static const variantPenalty = 0.3;

  static const autoThreshold = 0.90;
  static const reviewThreshold = 0.70;

  static MatchDecision decide(double score) => score >= autoThreshold
      ? MatchDecision.auto
      : score >= reviewThreshold
          ? MatchDecision.review
          : MatchDecision.none;

  /// Score von 0.0 bis 1.0. Gleiche ISRC ergibt immer 1.0.
  ///
  /// Fehlt Dauer oder Album auf einer Seite (z. B. Spotify-Datenexport),
  /// wird ihr Gewicht anteilig auf die übrigen Merkmale verteilt.
  static MatchScore score(MatchInput a, MatchInput b) {
    var titleSim = textSimilarity(a.normTitle.base, b.normTitle.base);
    // „Pt. 1“ ≠ „Pt. 2“, „Symphony No. 5“ ≠ „No. 9“: andere Zahlen im Titel
    // bedeuten fast immer einen anderen Song.
    if (!_sameNumbers(a.normTitle.base, b.normTitle.base)) titleSim *= 0.5;
    final artistSim = artistSimilarity(a.normArtists, b.normArtists);
    final durationSim = durationSimilarity(a.durationMs, b.durationMs);
    final albumSim = (a.normAlbum == null || b.normAlbum == null || a.normAlbum!.isEmpty || b.normAlbum!.isEmpty)
        ? null
        : textSimilarity(a.normAlbum!, b.normAlbum!);

    var weighted = titleWeight * titleSim + artistWeight * artistSim;
    var weights = titleWeight + artistWeight;
    if (durationSim != null) {
      weighted += durationWeight * durationSim;
      weights += durationWeight;
    }
    if (albumSim != null) {
      weighted += albumWeight * albumSim;
      weights += albumWeight;
    }
    final differing = a.normTitle.flags.difference(b.normTitle.flags).length +
        b.normTitle.flags.difference(a.normTitle.flags).length;
    final penalty = differing * variantPenalty;
    final isrcMatch = a.isrc != null && a.isrc == b.isrc;
    final total = isrcMatch ? 1.0 : max(0.0, weighted / weights - penalty);

    return MatchScore(
      total: total,
      title: titleSim,
      artist: artistSim,
      duration: durationSim,
      album: albumSim,
      penalty: penalty,
      isrcMatch: isrcMatch,
    );
  }

  /// Hauptkünstler der einen Seite gegen alle Künstler der anderen (und
  /// umgekehrt), der bessere Wert zählt. So passt „Daft Punk“ zu
  /// „Daft Punk, Pharrell Williams“ und Features in anderer Reihenfolge.
  static double artistSimilarity(List<String> a, List<String> b) {
    if (a.isEmpty || b.isEmpty) return 0;
    var best = 0.0;
    for (final x in b) {
      best = max(best, textSimilarity(a.first, x));
    }
    for (final x in a) {
      best = max(best, textSimilarity(x, b.first));
    }
    return best;
  }

  static final _number = RegExp(r'\b\d+\b');

  static bool _sameNumbers(String a, String b) {
    final na = {for (final m in _number.allMatches(a)) int.parse(m[0]!)};
    final nb = {for (final m in _number.allMatches(b)) int.parse(m[0]!)};
    return na.length == nb.length && na.containsAll(nb);
  }

  /// ±2 s = 1.0, bis ±10 s linear fallend auf 0.
  static double? durationSimilarity(int? a, int? b) {
    if (a == null || b == null || a <= 0 || b <= 0) return null;
    final diff = (a - b).abs() / 1000;
    if (diff <= 2) return 1;
    if (diff >= 10) return 0;
    return 1 - (diff - 2) / 8;
  }
}
