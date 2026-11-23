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
        child: const LehrerzeitApp(),
      ),
    );
    await tester.pumpAndSettle();
    return db;
  }

  testWidgets('boots on Start tab with seeded categories', (tester) async {
    await pumpApp(tester);

    expect(find.text('LehrerZeit'), findsOneWidget);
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
