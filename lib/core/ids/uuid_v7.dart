import 'dart:math';
import 'dart:typed_data';

/// Erzeugt UUIDs der Version 7 (RFC 9562).
///
/// Aufbau: 48 Bit Unix-Zeit in Millisekunden, 4 Bit Version, 12 Bit Zähler,
/// 2 Bit Variante, 62 Bit Zufall. IDs sind dadurch zeitlich sortierbar und
/// innerhalb eines Generators streng monoton steigend, auch wenn mehrere IDs
/// in derselben Millisekunde entstehen.
class UuidV7 {
  UuidV7({Random? random, int Function()? clock})
      : _random = random ?? Random.secure(),
        _clock = clock ?? _systemClock;

  static int _systemClock() => DateTime.now().millisecondsSinceEpoch;

  final Random _random;
  final int Function() _clock;

  int _lastMillis = -1;
  int _counter = 0;

  /// Neue UUID als String im Format `xxxxxxxx-xxxx-7xxx-yxxx-xxxxxxxxxxxx`.
  String generate() => format(generateBytes());

  /// Neue UUID als 16 Bytes.
  Uint8List generateBytes() {
    var millis = _clock();
    if (millis <= _lastMillis) {
      // Gleiche Millisekunde oder Uhr zurückgesprungen: Zähler erhöhen.
      millis = _lastMillis;
      _counter++;
      if (_counter > 0xFFF) {
        // Zähler erschöpft: in die nächste Millisekunde ausweichen.
        millis = _lastMillis + 1;
        _counter = _random.nextInt(0x800);
      }
    } else {
      // Startwert in der unteren Hälfte, damit Platz zum Hochzählen bleibt.
      _counter = _random.nextInt(0x800);
    }
    _lastMillis = millis;

    final b = Uint8List(16);
    b[0] = (millis >> 40) & 0xFF;
    b[1] = (millis >> 32) & 0xFF;
    b[2] = (millis >> 24) & 0xFF;
    b[3] = (millis >> 16) & 0xFF;
    b[4] = (millis >> 8) & 0xFF;
    b[5] = millis & 0xFF;
    b[6] = 0x70 | ((_counter >> 8) & 0x0F); // Version 7
    b[7] = _counter & 0xFF;
    b[8] = 0x80 | _random.nextInt(0x40); // Variante 10xx
    for (var i = 9; i < 16; i++) {
      b[i] = _random.nextInt(256);
    }
    return b;
  }

  /// Liest den Zeitstempel (ms seit Epoch) aus einer UUIDv7.
  static int timestampOf(String uuid) {
    final hex = uuid.replaceAll('-', '').substring(0, 12);
    return int.parse(hex, radix: 16);
  }

  static String format(Uint8List b) {
    final hex = StringBuffer();
    for (var i = 0; i < 16; i++) {
      if (i == 4 || i == 6 || i == 8 || i == 10) hex.write('-');
      hex.write(b[i].toRadixString(16).padLeft(2, '0'));
    }
    return hex.toString();
  }
}
