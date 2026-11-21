import 'dart:math';

/// Hybrid Logical Clock: Zeitstempel, die über mehrere Geräte hinweg eine
/// eindeutige, kausal korrekte Reihenfolge von Änderungen ergeben – auch wenn
/// die Uhren der Geräte nicht exakt gleich gehen.
///
/// Wird jetzt schon in jede Änderung geschrieben, damit der optionale
/// Geräte-Sync (Phase 3) ohne Umbau des Datenmodells möglich ist.
class Hlc implements Comparable<Hlc> {
  const Hlc(this.millis, this.counter, this.node)
      : assert(millis >= 0),
        assert(counter >= 0 && counter <= maxCounter);

  static const maxCounter = 0xFFFF;

  /// Physikalische Zeit in ms seit Epoch.
  final int millis;

  /// Logischer Zähler für Ereignisse in derselben Millisekunde.
  final int counter;

  /// Geräte-ID (bricht Gleichstände eindeutig auf).
  final String node;

  /// Kodiert als String, der lexikografisch korrekt sortiert.
  String pack() =>
      '${millis.toString().padLeft(15, '0')}:${counter.toString().padLeft(5, '0')}:$node';

  static Hlc parse(String packed) {
    final first = packed.indexOf(':');
    final second = packed.indexOf(':', first + 1);
    if (first < 0 || second < 0) {
      throw FormatException('Ungültiger HLC-Wert', packed);
    }
    return Hlc(
      int.parse(packed.substring(0, first)),
      int.parse(packed.substring(first + 1, second)),
      packed.substring(second + 1),
    );
  }

  @override
  int compareTo(Hlc other) {
    final byTime = millis.compareTo(other.millis);
    if (byTime != 0) return byTime;
    final byCounter = counter.compareTo(other.counter);
    if (byCounter != 0) return byCounter;
    return node.compareTo(other.node);
  }

  bool operator >(Hlc other) => compareTo(other) > 0;
  bool operator <(Hlc other) => compareTo(other) < 0;

  @override
  bool operator ==(Object other) =>
      other is Hlc &&
      other.millis == millis &&
      other.counter == counter &&
      other.node == node;

  @override
  int get hashCode => Object.hash(millis, counter, node);

  @override
  String toString() => pack();
}

class ClockDriftException implements Exception {
  ClockDriftException(this.remote, this.wallMillis);
  final Hlc remote;
  final int wallMillis;

  @override
  String toString() =>
      'ClockDriftException: Entfernter Zeitstempel $remote liegt zu weit '
      'in der Zukunft (lokale Zeit $wallMillis).';
}

/// Erzeugt HLC-Zeitstempel für ein Gerät.
class HlcClock {
  HlcClock(
    this.node, {
    int Function()? clock,
    Hlc? last,
    this.maxDrift = const Duration(hours: 1),
  })  : _clock = clock ?? _systemClock,
        _last = last ?? Hlc(0, 0, node);

  static int _systemClock() => DateTime.now().millisecondsSinceEpoch;

  final String node;
  final int Function() _clock;
  final Duration maxDrift;
  Hlc _last;

  Hlc get last => _last;

  /// Zeitstempel für eine lokale Änderung.
  Hlc now() {
    final wall = _clock();
    if (wall > _last.millis) {
      _last = Hlc(wall, 0, node);
    } else {
      _last = _increment(_last.millis, _last.counter);
    }
    return _last;
  }

  /// Uhr nach Empfang eines entfernten Zeitstempels vorstellen.
  Hlc receive(Hlc remote) {
    final wall = _clock();
    if (remote.millis - wall > maxDrift.inMilliseconds) {
      throw ClockDriftException(remote, wall);
    }
    final millis = max(wall, max(_last.millis, remote.millis));
    int counter;
    if (millis == _last.millis && millis == remote.millis) {
      counter = max(_last.counter, remote.counter) + 1;
    } else if (millis == _last.millis) {
      counter = _last.counter + 1;
    } else if (millis == remote.millis) {
      counter = remote.counter + 1;
    } else {
      counter = 0;
    }
    _last = counter > Hlc.maxCounter
        ? Hlc(millis + 1, 0, node)
        : Hlc(millis, counter, node);
    return _last;
  }

  Hlc _increment(int millis, int counter) => counter >= Hlc.maxCounter
      ? Hlc(millis + 1, 0, node)
      : Hlc(millis, counter + 1, node);
}
