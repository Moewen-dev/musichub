import 'dart:math';

/// Jaro-Winkler-Ähnlichkeit (0.0–1.0), gut für kurze Zeichenketten mit
/// Tippfehlern. Gemeinsamer Anfang zählt stärker.
double jaroWinkler(String a, String b, {double prefixScale = 0.1}) {
  if (a == b) return 1;
  if (a.isEmpty || b.isEmpty) return 0;
  final range = max(0, max(a.length, b.length) ~/ 2 - 1);
  final aMatched = List.filled(a.length, false);
  final bMatched = List.filled(b.length, false);
  var matches = 0;
  for (var i = 0; i < a.length; i++) {
    final from = max(0, i - range);
    final to = min(b.length - 1, i + range);
    for (var j = from; j <= to; j++) {
      if (bMatched[j] || a.codeUnitAt(i) != b.codeUnitAt(j)) continue;
      aMatched[i] = bMatched[j] = true;
      matches++;
      break;
    }
  }
  if (matches == 0) return 0;

  var transpositions = 0;
  var k = 0;
  for (var i = 0; i < a.length; i++) {
    if (!aMatched[i]) continue;
    while (!bMatched[k]) {
      k++;
    }
    if (a.codeUnitAt(i) != b.codeUnitAt(k)) transpositions++;
    k++;
  }
  final m = matches.toDouble();
  final jaro = (m / a.length + m / b.length + (m - transpositions / 2) / m) / 3;

  var prefix = 0;
  for (var i = 0; i < min(4, min(a.length, b.length)); i++) {
    if (a.codeUnitAt(i) != b.codeUnitAt(i)) break;
    prefix++;
  }
  return jaro + prefix * prefixScale * (1 - jaro);
}

/// Anteil gemeinsamer Wörter (Dice-Koeffizient). Wörter gelten als gleich,
/// wenn ihre Jaro-Winkler-Ähnlichkeit ≥ [tokenThreshold] ist (Tippfehler).
/// Reihenfolge egal: „Tom Petty and the Heartbreakers“ ≈ „Heartbreakers …“.
double tokenSimilarity(String a, String b, {double tokenThreshold = 0.92}) {
  final ta = a.split(' ').where((t) => t.isNotEmpty).toList();
  final tb = b.split(' ').where((t) => t.isNotEmpty).toList();
  if (ta.isEmpty || tb.isEmpty) return ta.isEmpty && tb.isEmpty ? 1 : 0;
  final used = List.filled(tb.length, false);
  var common = 0;
  for (final t in ta) {
    for (var j = 0; j < tb.length; j++) {
      if (used[j]) continue;
      if (t == tb[j] || jaroWinkler(t, tb[j]) >= tokenThreshold) {
        used[j] = true;
        common++;
        break;
      }
    }
  }
  return 2 * common / (ta.length + tb.length);
}

/// Ähnlichkeit zweier bereits normalisierter Texte: Mittel aus
/// Zeichen- und Wortebene. Jaro-Winkler allein ist bei gleichem Anfang zu
/// großzügig („love“ ↔ „love story“ ≈ 0,88), die Wortebene gleicht das aus.
double textSimilarity(String a, String b) {
  if (a == b) return 1;
  return (jaroWinkler(a, b) + tokenSimilarity(a, b)) / 2;
}
