/// Normalisierung von Titeln, Künstlern und Alben für den Vergleich
/// (Pflichtenheft Kap. 5).
library;

/// Fassungen, die einen anderen Song bedeuten. Unterscheiden sich zwei Titel
/// hierin, wird der Score abgewertet.
enum VariantFlag { live, remix, acoustic, instrumental, karaoke, demo }

class NormalizedTitle {
  const NormalizedTitle(this.base, this.flags);

  /// Kern des Titels: klein, ohne Akzente, Satzzeichen und Zusätze.
  final String base;
  final Set<VariantFlag> flags;

  @override
  String toString() => '$base ${flags.map((f) => f.name)}';
}

final _bracket = RegExp(r'\(([^()]*)\)|\[([^\[\]]*)\]|\{([^{}]*)\}');
final _dashSuffix = RegExp(r'\s+[-–—]\s+(.*)$');
final _inlineFeat = RegExp(r'\s+(?:feat\.?|ft\.?|featuring)\s+.*$');
final _part = RegExp(r'\b(?:part|pt\.?|vol\.?|volume|teil|chapter)\s*(\d+|[ivx]+)\b');
final _apostrophes = RegExp(r"['’‘`´]");
final _nonWord = RegExp(r'[^\p{L}\p{N}]+', unicode: true);
final _spaces = RegExp(r'\s+');

final _flagPatterns = {
  VariantFlag.live: RegExp(r'\b(live|en vivo|ao vivo|in concert)\b'),
  VariantFlag.remix: RegExp(r'\b(remix|rmx|rework|bootleg|remixed)\b'),
  VariantFlag.acoustic: RegExp(r'\b(acoustic|akustik|unplugged|stripped)\b'),
  VariantFlag.instrumental: RegExp(r'\b(instrumental)\b'),
  VariantFlag.karaoke: RegExp(r'\b(karaoke|originally performed|in the style of)\b'),
  VariantFlag.demo: RegExp(r'\b(demo)\b'),
};

/// Normalisiert einen Songtitel. [version] ist die getrennt gelieferte
/// Fassung (Tidal), sie wird wie ein Klammerzusatz behandelt.
///
/// Klammerzusätze und „ - Zusatz“ (Remastered 2011, Radio Edit, feat. …)
/// fallen aus dem Kern heraus. Daraus werden nur die [VariantFlag]s und
/// Teil-Nummern („Part 2“) übernommen, damit „Teil 1“ ≠ „Teil 2“ bleibt.
NormalizedTitle normalizeTitle(String title, [String? version]) {
  var text = foldText(title);
  final suffixes = <String>[];
  if (version != null && version.trim().isNotEmpty) suffixes.add(foldText(version));

  text = text.replaceAllMapped(_bracket, (m) {
    suffixes.add(m[1] ?? m[2] ?? m[3] ?? '');
    return ' ';
  });
  final dash = _dashSuffix.firstMatch(text);
  if (dash != null) {
    suffixes.add(dash[1]!);
    text = text.substring(0, dash.start);
  }
  text = text.replaceFirst(_inlineFeat, '');

  final flags = <VariantFlag>{};
  final parts = <String>[];
  for (final s in suffixes) {
    for (final e in _flagPatterns.entries) {
      if (e.value.hasMatch(s)) flags.add(e.key);
    }
    for (final m in _part.allMatches(s)) {
      parts.add('part ${m[1]}');
    }
  }

  var base = _clean(text);
  if (base.isEmpty) base = _clean(foldText(title)); // Titel bestand nur aus Klammern
  if (parts.isNotEmpty) base = '$base ${parts.join(' ')}';
  return NormalizedTitle(base, flags);
}

/// Normalisiert einen Künstlernamen („The Beatles“ → „beatles“).
String normalizeArtist(String name) {
  var s = _clean(foldText(name).replaceAll('&', ' and ').replaceAll('+', ' and '));
  if (s.startsWith('the ')) s = s.substring(4);
  return s;
}

/// Normalisiert einen Albumtitel (Deluxe, Remastered usw. fallen weg).
String normalizeAlbum(String title) => normalizeTitle(title).base;

/// Kleinschreibung, Akzente entfernen, Ligaturen auflösen, Apostrophe weg.
String foldText(String input) {
  final lower = input.toLowerCase();
  final out = StringBuffer();
  for (final rune in lower.runes) {
    final ch = String.fromCharCode(rune);
    out.write(_fold[ch] ?? ch);
  }
  return out.toString().replaceAll(_apostrophes, '');
}

String _clean(String s) => s.replaceAll('&', ' and ').replaceAll(_nonWord, ' ').replaceAll(_spaces, ' ').trim();

/// Dart hat keine Unicode-Normalisierung (NFD) eingebaut, daher eine Tabelle
/// für die gängigen lateinischen Zeichen.
const _fold = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ā': 'a', 'ă': 'a', 'ą': 'a',
  'ç': 'c', 'ć': 'c', 'č': 'c', 'ĉ': 'c',
  'ď': 'd', 'đ': 'd', 'ð': 'd',
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ē': 'e', 'ė': 'e', 'ę': 'e', 'ě': 'e',
  'ğ': 'g', 'ģ': 'g',
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ī': 'i', 'į': 'i', 'ı': 'i',
  'ķ': 'k', 'ĺ': 'l', 'ļ': 'l', 'ľ': 'l', 'ł': 'l',
  'ñ': 'n', 'ń': 'n', 'ņ': 'n', 'ň': 'n',
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o', 'ō': 'o', 'ő': 'o',
  'ŕ': 'r', 'ř': 'r',
  'ś': 's', 'ş': 's', 'š': 's', 'ș': 's', 'ß': 'ss',
  'ţ': 't', 'ť': 't', 'ț': 't', 'þ': 'th',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ū': 'u', 'ů': 'u', 'ű': 'u', 'ų': 'u',
  'ý': 'y', 'ÿ': 'y',
  'ź': 'z', 'ż': 'z', 'ž': 'z',
  'æ': 'ae', 'œ': 'oe',
  '‐': '-', '‑': '-', '‒': '-', '–': '-', '—': '-',
};
