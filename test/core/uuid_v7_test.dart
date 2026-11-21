import 'package:flutter_test/flutter_test.dart';
import 'package:musichub/core/ids/uuid_v7.dart';

void main() {
  final pattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  test('erzeugt gültige UUIDv7 (Version 7, Variante 10)', () {
    final gen = UuidV7();
    for (var i = 0; i < 1000; i++) {
      expect(gen.generate(), matches(pattern));
    }
  });

  test('enthält den Zeitstempel', () {
    const millis = 1763726400000; // 2025-11-21
    final gen = UuidV7(clock: () => millis);
    expect(UuidV7.timestampOf(gen.generate()), millis);
  });

  test('ist streng monoton, auch in derselben Millisekunde', () {
    final gen = UuidV7(clock: () => 1000);
    var previous = gen.generate();
    for (var i = 0; i < 10000; i++) {
      final next = gen.generate();
      expect(next.compareTo(previous), greaterThan(0), reason: '$next <= $previous');
      previous = next;
    }
  });

  test('bleibt monoton, wenn die Uhr zurückspringt', () {
    var now = 5000;
    final gen = UuidV7(clock: () => now);
    final a = gen.generate();
    now = 4000;
    final b = gen.generate();
    expect(b.compareTo(a), greaterThan(0));
  });

  test('keine Duplikate', () {
    final gen = UuidV7();
    final ids = {for (var i = 0; i < 50000; i++) gen.generate()};
    expect(ids, hasLength(50000));
  });
}
