import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/matching/match_scorer.dart';
import 'package:musichub/core/matching/normalize.dart';
import 'package:musichub/core/matching/similarity.dart';

MatchInput song(String title, String artist, {int? sec, String? album, String? version, String? isrc}) =>
    MatchInput(
      title: title,
      version: version,
      artists: artist.split(' | '),
      durationMs: sec == null ? null : sec * 1000,
      album: album,
      isrc: isrc,
    );

void main() {
  group('Normalisierung', () {
    test('Zusätze, feat. und Remaster fallen weg', () {
      expect(normalizeTitle('Get Lucky (feat. Pharrell Williams)').base, 'get lucky');
      expect(normalizeTitle('Get Lucky feat. Pharrell Williams').base, 'get lucky');
      expect(normalizeTitle('Here Comes the Sun - Remastered 2009').base, 'here comes the sun');
      expect(normalizeTitle('Bohemian Rhapsody [2011 Remaster]').base, 'bohemian rhapsody');
      expect(normalizeTitle('Wonderwall', 'Remastered').base, 'wonderwall');
    });

    test('Akzente, Apostrophe, Satzzeichen, Ligaturen', () {
      expect(normalizeTitle("Don't Stop Me Now").base, 'dont stop me now');
      expect(normalizeTitle('Déjà Vu').base, 'deja vu');
      expect(normalizeTitle('Straße & Mädchen!').base, 'strasse and madchen');
      expect(normalizeArtist('Beyoncé'), 'beyonce');
      expect(normalizeArtist('The Beatles'), 'beatles');
      expect(normalizeArtist('Simon & Garfunkel'), 'simon and garfunkel');
    });

    test('Fassungen werden erkannt, aber nur in Zusätzen', () {
      expect(normalizeTitle('Halo - Live').flags, {VariantFlag.live});
      expect(normalizeTitle('Halo (Acoustic Version)').flags, {VariantFlag.acoustic});
      expect(normalizeTitle('Titanium (David Guetta Remix)').flags, {VariantFlag.remix});
      expect(normalizeTitle('Song', 'Instrumental').flags, {VariantFlag.instrumental});
      // „Live“ im eigentlichen Titel ist keine Live-Fassung.
      expect(normalizeTitle('Live Forever').flags, isEmpty);
      expect(normalizeTitle('Live and Let Die - 2018 Remaster').flags, isEmpty);
    });

    test('Teil-Nummern bleiben erhalten', () {
      expect(normalizeTitle('Another Brick in the Wall, Pt. 2').base, 'another brick in the wall pt 2');
      expect(normalizeTitle('Shine On (Part 1)').base, 'shine on part 1');
      expect(normalizeTitle('Shine On (Part 1)').base, isNot(normalizeTitle('Shine On (Part 2)').base));
    });

    test('Titel nur aus Klammern bleibt erhalten', () {
      expect(normalizeTitle('(What’s the Story) Morning Glory?').base, 'morning glory');
      expect(normalizeTitle('(Untitled)').base, 'untitled');
    });
  });

  group('Ähnlichkeit', () {
    test('Jaro-Winkler Grundwerte', () {
      expect(jaroWinkler('martha', 'marhta'), closeTo(0.961, 0.001));
      expect(jaroWinkler('abc', 'abc'), 1);
      expect(jaroWinkler('abc', 'xyz'), 0);
      expect(jaroWinkler('', 'abc'), 0);
    });

    test('Wortebene: Reihenfolge egal, Tippfehler toleriert', () {
      expect(tokenSimilarity('heartbreakers tom petty', 'tom petty heartbreakers'), 1);
      expect(tokenSimilarity('believe', 'beleive'), 1);
      expect(tokenSimilarity('love', 'love story'), closeTo(0.667, 0.01));
    });

    test('Dauer: ±2 s voll, ab 10 s null', () {
      expect(MatchScorer.durationSimilarity(200000, 201500), 1);
      expect(MatchScorer.durationSimilarity(200000, 206000), closeTo(0.5, 0.001));
      expect(MatchScorer.durationSimilarity(200000, 215000), 0);
      expect(MatchScorer.durationSimilarity(null, 215000), isNull);
    });
  });

  // Fester Testdatensatz typischer Fälle. Wird mit echten Fällen aus der
  // Bibliothek erweitert (Ziel ≥ 200, Projektplan M4).
  group('Testdatensatz', () {
    final cases = <(String, MatchInput, MatchInput, MatchDecision)>[
      // ── gleiche Songs ──
      ('identisch', song('One More Time', 'Daft Punk', sec: 320, album: 'Discovery'),
          song('One More Time', 'Daft Punk', sec: 320, album: 'Discovery'), MatchDecision.auto),
      ('Remaster-Zusatz', song('Here Comes the Sun - Remastered 2009', 'The Beatles', sec: 185, album: 'Abbey Road (Remastered)'),
          song('Here Comes the Sun', 'Beatles', sec: 186, album: 'Abbey Road', version: 'Remastered 2009'), MatchDecision.auto),
      ('feat. im Titel vs. Künstlerliste', song('Get Lucky (feat. Pharrell Williams)', 'Daft Punk | Pharrell Williams', sec: 369),
          song('Get Lucky', 'Daft Punk | Pharrell Williams | Nile Rodgers', sec: 367), MatchDecision.auto),
      ('Feature-Künstler zuerst', song('Stay', 'Justin Bieber | The Kid LAROI', sec: 141),
          song('STAY (with Justin Bieber)', 'The Kid LAROI | Justin Bieber', sec: 141), MatchDecision.auto),
      ('Akzente', song('Déjà Vu', 'Beyoncé | JAY-Z', sec: 240), song('Deja Vu', 'Beyonce | Jay-Z', sec: 240),
          MatchDecision.auto),
      ('Apostroph-Varianten', song("Don't Stop Me Now", 'Queen', sec: 209), song('Don’t Stop Me Now', 'Queen', sec: 210),
          MatchDecision.auto),
      ('Radio Edit, Dauer etwas anders', song('Titanium (feat. Sia)', 'David Guetta | Sia', sec: 245),
          song('Titanium - Radio Edit', 'David Guetta', sec: 246), MatchDecision.auto),
      ('Datenexport ohne Dauer/Album', song('Aerodynamic', 'Daft Punk'),
          song('Aerodynamic', 'Daft Punk', sec: 212, album: 'Discovery'), MatchDecision.auto),
      ('gleiche ISRC trotz anderem Titel', song('Song A', 'X', isrc: 'GBDUW0000059'),
          song('Song A (2011 Mix)', 'X', isrc: 'GBDUW0000059'), MatchDecision.auto),
      ('Simon & Garfunkel / and', song('The Boxer', 'Simon & Garfunkel', sec: 308),
          song('The Boxer', 'Simon and Garfunkel', sec: 309), MatchDecision.auto),
      ('Tippfehler im Titel', song('Beleive', 'Cher', sec: 239), song('Believe', 'Cher', sec: 239), MatchDecision.auto),
      ('Satzzeichen-Titel', song('D.A.N.C.E.', 'Justice', sec: 242), song('DANCE', 'Justice', sec: 243),
          MatchDecision.review),

      // ── unsichere Fälle → Prüfliste ──
      ('Live vs. Studio', song('Halo - Live', 'Beyoncé', sec: 262), song('Halo', 'Beyoncé', sec: 261),
          MatchDecision.review),
      ('Remix vs. Original', song('Titanium (Alesso Remix)', 'David Guetta', sec: 245),
          song('Titanium', 'David Guetta', sec: 245), MatchDecision.review),
      ('Dauer weit daneben', song('Wonderwall', 'Oasis', sec: 258), song('Wonderwall', 'Oasis', sec: 300),
          MatchDecision.review),

      // ── andere Songs ──
      ('anderer Künstler, gleicher Titel', song('Hurt', 'Nine Inch Nails', sec: 373),
          song('Hurt', 'Johnny Cash', sec: 218), MatchDecision.none),
      ('anderer Titel, gleicher Künstler', song('One More Time', 'Daft Punk', sec: 320),
          song('Digital Love', 'Daft Punk', sec: 301), MatchDecision.none),
      ('Teil 1 vs. Teil 2', song('Another Brick in the Wall, Pt. 1', 'Pink Floyd', sec: 191),
          song('Another Brick in the Wall, Pt. 2', 'Pink Floyd', sec: 239), MatchDecision.none),
      ('Karaoke-Version', song('Rolling in the Deep', 'Adele', sec: 228),
          song('Rolling in the Deep (Karaoke Version)', 'Karaoke Hits Band', sec: 229), MatchDecision.none),
      ('ähnlicher Titelanfang', song('Love', 'Kendrick Lamar', sec: 213),
          song('Love Story', 'Taylor Swift', sec: 235), MatchDecision.none),
    ];

    for (final (name, a, b, expected) in cases) {
      test(name, () {
        final s = MatchScorer.score(a, b);
        expect(MatchScorer.decide(s.total), expected, reason: s.toString());
        // Symmetrie: Reihenfolge der Seiten ist egal.
        expect(MatchScorer.score(b, a).total, closeTo(s.total, 1e-9));
      });
    }
  });
}
