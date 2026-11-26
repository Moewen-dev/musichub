/// Sortierschlüssel für Playlist-Einträge.
///
/// Beim Import wird jeder Eintrag mit einem gleichmäßig verteilten Schlüssel
/// versehen. Die lexikografische Reihenfolge entspricht der Position. Später
/// (M5, Drag & Drop) werden zwischen zwei Schlüsseln neue erzeugt, ohne die
/// anderen Einträge anzufassen (Fractional Indexing).
String sortKeyForIndex(int index) {
  if (index < 0) throw RangeError.value(index, 'index');
  // Abstand 1024 lässt Platz für spätere Einfügungen dazwischen.
  return 'a${(index * 1024).toRadixString(36).padLeft(8, '0')}';
}
