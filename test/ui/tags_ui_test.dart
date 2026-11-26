import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musichub/app/app_services.dart';
import 'package:musichub/core/library/library_query.dart';
import 'package:musichub/core/library/library_writer.dart';
import 'package:musichub/core/library/tags.dart';
import 'package:musichub/core/model/remote.dart';
import 'package:musichub/ui/app.dart';

void main() {
  late AppServices services;

  setUp(() => services = AppServices.inMemory());
  tearDown(() => services.dispose());

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MusicHubApp(services: services));
    await tester.pumpAndSettle();
  }

  void seed() {
    final w = LibraryWriter(services.database);
    for (final (id, title) in [('t1', 'One More Time'), ('t2', 'Aerodynamic')]) {
      w.upsertTrack(RemoteTrack(service: 'tidal', id: id, title: title, artists: const [RemoteArtist(name: 'Daft Punk')]));
    }
  }

  testWidgets('Tag über das Song-Menü anlegen, vergeben und danach filtern', (tester) async {
    seed();
    await pump(tester);
    await tester.tap(find.byTooltip('Aktionen').first); // Aerodynamic (nach Künstler, dann Titel)
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tags …'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Neuer Tag'), 'Workout');
    await tester.tap(find.byTooltip('Tag anlegen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fertig'));
    await tester.pumpAndSettle();

    expect(find.text('Workout'), findsOneWidget, reason: 'Etikett an der Zeile');
    final tag = TagEditor(services.database).tags().single;
    expect(LibraryQuery(services.database).tracks(tagId: tag.id).single.title, 'Aerodynamic');

    await tester.tap(find.byTooltip('Nach Tag filtern'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Workout').last);
    await tester.pumpAndSettle();
    expect(find.text('1 von 2 Songs'), findsOneWidget);
    expect(find.text('One More Time'), findsNothing);
  });

  testWidgets('Tags für mehrere ausgewählte Songs', (tester) async {
    seed();
    TagEditor(services.database).create('Chillig');
    await pump(tester);
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Alle auswählen'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tags …')); // 911 px → kompakte Leiste
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fertig'));
    await tester.pumpAndSettle();
    expect(TagEditor(services.database).tags().single.trackCount, 2);
    expect(find.text('Chillig'), findsNWidgets(2));
  });
}
