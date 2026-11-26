/// Sortierschlüssel für Playlist-Einträge (Fractional Indexing).
///
/// Die lexikografische Reihenfolge der Schlüssel ist die Position. Zum
/// Umsortieren wird zwischen zwei Nachbarn ein neuer Schlüssel erzeugt
/// ([keyBetween]); alle anderen Einträge bleiben unverändert. Das hält
/// Änderungen klein und macht sie beim Geräte-Sync konfliktarm.
library;

const _digits = '0123456789abcdefghijklmnopqrstuvwxyz';
const _base = 36;

/// Gleichmäßig verteilte Schlüssel für den Import.
String sortKeyForIndex(int index) {
  if (index < 0) throw RangeError.value(index, 'index');
  // Abstand 1024 lässt Platz für spätere Einfügungen dazwischen.
  return 'a${(index * 1024).toRadixString(36).padLeft(8, '0')}';
}

/// Schlüssel echt zwischen [before] und [after] (`null` = Anfang/Ende).
///
/// Schlüssel bestehen aus `0-9a-z` und werden als Nachkommastellen einer
/// Zahl zur Basis 36 gelesen. Erzeugte Schlüssel enden nie auf `0`, so bleibt
/// immer Platz für weitere Einfügungen.
String keyBetween(String? before, String? after) {
  final a = before ?? '';
  if (after != null && a.compareTo(after) >= 0) {
    throw ArgumentError('before ($before) muss kleiner sein als after ($after)');
  }
  for (final k in [a, ?after]) {
    for (final c in k.split('')) {
      if (!_digits.contains(c)) throw ArgumentError.value(k, 'key', 'nur 0-9 und a-z erlaubt');
    }
  }
  return _midpoint(a, after);
}

/// Mittelwert zweier Ziffernfolgen, `b == null` steht für 1,0.
String _midpoint(String a, String? b) {
  if (b != null) {
    // Gemeinsamen Anfang übernehmen (fehlende Stellen von a zählen als 0).
    var n = 0;
    while (n < b.length && (n < a.length ? a[n] : '0') == b[n]) {
      n++;
    }
    if (n > 0) {
      return b.substring(0, n) + _midpoint(n < a.length ? a.substring(n) : '', b.substring(n));
    }
  }
  final digitA = a.isEmpty ? 0 : _digits.indexOf(a[0]);
  final digitB = b == null ? _base : _digits.indexOf(b[0]);
  if (digitB - digitA > 1) {
    return _digits[(digitA + digitB) ~/ 2];
  }
  // Benachbarte Ziffern: entweder reicht die erste Ziffer von b (wenn danach
  // noch etwas ungleich 0 kommt, sonst wäre der Wert gleich b), oder es geht
  // eine Stelle tiefer.
  if (b != null && b.substring(1).split('').any((c) => c != '0')) return b[0];
  return _digits[digitA] + _midpoint(a.isEmpty ? '' : a.substring(1), null);
}

/// [count] aufsteigende Schlüssel zwischen [before] und [after].
///
/// Halbiert den Bereich rekursiv, damit die Schlüssel auch bei vielen
/// Einträgen kurz bleiben (Länge wächst nur logarithmisch).
List<String> keysBetween(String? before, String? after, int count) {
  if (count <= 0) return const [];
  final mid = keyBetween(before, after);
  final left = count ~/ 2;
  return [
    ...keysBetween(before, mid, left),
    mid,
    ...keysBetween(mid, after, count - left - 1),
  ];
}
