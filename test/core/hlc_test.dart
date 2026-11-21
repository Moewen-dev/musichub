import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/sync/hlc.dart';

void main() {
  test('pack/parse ist verlustfrei', () {
    const hlc = Hlc(1763726400000, 42, 'gerät-a');
    expect(Hlc.parse(hlc.pack()), hlc);
  });

  test('String-Sortierung entspricht der HLC-Reihenfolge', () {
    final values = [
      const Hlc(2000, 0, 'a'),
      const Hlc(1000, 5, 'b'),
      const Hlc(1000, 5, 'a'),
      const Hlc(1000, 12, 'a'),
      const Hlc(999, 99, 'z'),
    ];
    final byHlc = [...values]..sort();
    final byString = [...values]..sort((x, y) => x.pack().compareTo(y.pack()));
    expect(byString, byHlc);
  });

  test('now() steigt bei gleicher Wanduhr über den Zähler', () {
    final clock = HlcClock('a', clock: () => 1000);
    final a = clock.now();
    final b = clock.now();
    expect(b > a, isTrue);
    expect(b.millis, 1000);
    expect(b.counter, a.counter + 1);
  });

  test('now() steigt, auch wenn die Wanduhr zurückspringt', () {
    var wall = 5000;
    final clock = HlcClock('a', clock: () => wall);
    final a = clock.now();
    wall = 3000;
    expect(clock.now() > a, isTrue);
  });

  test('receive() liegt nach lokalem und entferntem Stand', () {
    final clock = HlcClock('a', clock: () => 1000);
    final local = clock.now();
    const remote = Hlc(1500, 7, 'b');
    final merged = clock.receive(remote);
    expect(merged > local, isTrue);
    expect(merged > remote, isTrue);
    expect(merged.node, 'a');
  });

  test('receive() lehnt Zeitstempel weit in der Zukunft ab', () {
    final clock = HlcClock('a', clock: () => 0);
    expect(
      () => clock.receive(const Hlc(10 * 3600 * 1000, 0, 'b')),
      throwsA(isA<ClockDriftException>()),
    );
  });
}
