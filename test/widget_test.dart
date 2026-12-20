import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:lehrerzeit/data/database.dart';
import 'package:lehrerzeit/main.dart';

void main() {
  setUpAll(() => initializeDateFormatting('de_DE'));

  Future<AppDatabase> pumpApp(WidgetTester tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [dbProvider.overrideWithValue(db)],
        child: const TimeTrackingApp(),
      ),
    );
    await tester.pumpAndSettle();
    return db;
  }

  testWidgets('boots on Start tab with seeded categories', (tester) async {
    await pumpApp(tester);

    expect(find.text('Time Tracking'), findsOneWidget);
    expect(find.text('Starten'), findsOneWidget);
    // Default categories seeded on first launch, incl. the custom one.
    expect(find.text('Unterricht'), findsOneWidget);
    expect(find.text('Koordination Inklusion'), findsOneWidget);
  });

  testWidgets('tapping a category starts the timer', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('Unterricht'));
    await tester.pump(); // start() kicks off
    await tester.pump(const Duration(seconds: 1)); // ticker fires once

    // Timer is now running: Stopp button replaces Starten.
    expect(find.text('Stopp'), findsOneWidget);
    expect(find.text('Starten'), findsNothing);
    // Active category name shows in the timer card (chip + card = 2).
    expect(find.text('Unterricht'), findsNWidgets(2));

    // Stop to cancel the periodic ticker before the test ends.
    await tester.tap(find.text('Stopp'));
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('a new task can be created and counted from the timer card',
      (tester) async {
    final db = await pumpApp(tester);

    await tester.tap(find.text('Korrekturen'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.text('Aufgabe wählen'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Neue Aufgabe'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    await tester.enterText(
        find.widgetWithText(TextField, 'Name'), 'LK1 Klausur 1');
    await tester.enterText(
        find.widgetWithText(TextField, 'Anzahl (optional)'), '28');
    await tester.pump();
    await tester.ensureVisible(find.text('Hinzufügen'));
    await tester.tap(find.text('Hinzufügen'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('LK1 Klausur 1'), findsOneWidget);
    expect(find.text('0 / 28'), findsOneWidget);
    await tester.tap(find.byTooltip('Eins mehr'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('1 / 28'), findsOneWidget);

    await tester.ensureVisible(find.text('Stopp'));
    await tester.tap(find.text('Stopp'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final rows = await tester
        .runAsync(() => db.entryDao.watchCompletedWithCategory().first);
    expect(rows!.single.task?.name, 'LK1 Klausur 1');
    // Let drift close the streams of the picker before the test ends.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('stopping the timer records an entry in the history',
      (tester) async {
    final db = await pumpApp(tester);

    await tester.tap(find.text('Korrekturen'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Stopp'));
    await tester.pump(); // stop() awaits the DB write
    await tester.pump(const Duration(milliseconds: 400)); // card animates out

    // Real DB I/O must run outside the fake-async test zone.
    final entries =
        await tester.runAsync(() => db.entryDao.watchAll().first);
    expect(entries!.length, 1);
    expect(entries.first.isRunning, false);
    expect(entries.first.endTime, isNotNull);
  });
}
