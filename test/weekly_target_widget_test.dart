import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:lehrerzeit/data/database.dart';
import 'package:lehrerzeit/main.dart';
import 'package:lehrerzeit/viewmodels/settings_viewmodel.dart';

void main() {
  setUpAll(() => initializeDateFormatting('de_DE'));

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    AppDatabase? db,
  }) async {
    final database = db ?? AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(database)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TimeTrackingApp(),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> goToSettings(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();
  }

  // Other settings (e.g. Bundesland) also show "Nicht festgelegt", so look
  // only inside the Wochenstunden tile.
  Finder inWeeklyTargetTile(String text) => find.descendant(
        of: find.widgetWithText(ListTile, 'Wochenstunden (Soll)'),
        matching: find.text(text),
      );

  // ── Einstellungen: Wochenstunden tile ──────────────────────────────────────

  group('WeeklyTarget settings tile', () {
    testWidgets('shows "Nicht festgelegt" when no target is set', (t) async {
      await pumpApp(t);
      await goToSettings(t);

      expect(find.text('Wochenstunden (Soll)'), findsOneWidget);
      expect(inWeeklyTargetTile('Nicht festgelegt'), findsOneWidget);
    });

    testWidgets('opens dialog on tap and saves a valid value', (t) async {
      final container = await pumpApp(t);
      await goToSettings(t);

      await t.tap(find.text('Wochenstunden (Soll)'));
      await t.pumpAndSettle();

      // Dialog is open.
      expect(find.text('Stunden pro Woche'), findsOneWidget);

      await t.enterText(find.byType(EditableText).last, '25,5');
      await t.tap(find.text('Speichern'));
      await t.pumpAndSettle();

      // Tile now shows the saved value.
      expect(find.text('25,5 h pro Woche'), findsOneWidget);

      // ViewModel also reflects the value.
      final hours = await container.read(weeklyTargetProvider.future);
      expect(hours, 25.5);
    });

    testWidgets('shows validation error for invalid input', (t) async {
      await pumpApp(t);
      await goToSettings(t);

      await t.tap(find.text('Wochenstunden (Soll)'));
      await t.pumpAndSettle();

      await t.enterText(find.byType(EditableText).last, 'abc');
      await t.tap(find.text('Speichern'));
      await t.pumpAndSettle();

      expect(find.text('Bitte 1–168 Stunden eingeben'), findsOneWidget);
      // Dialog stays open.
      expect(find.text('Stunden pro Woche'), findsOneWidget);
    });

    testWidgets('shows validation error for 0', (t) async {
      await pumpApp(t);
      await goToSettings(t);

      await t.tap(find.text('Wochenstunden (Soll)'));
      await t.pumpAndSettle();

      await t.enterText(find.byType(EditableText).last, '0');
      await t.tap(find.text('Speichern'));
      await t.pumpAndSettle();

      expect(find.text('Bitte 1–168 Stunden eingeben'), findsOneWidget);
    });

    testWidgets('cancel closes dialog without saving', (t) async {
      final container = await pumpApp(t);
      await goToSettings(t);

      await t.tap(find.text('Wochenstunden (Soll)'));
      await t.pumpAndSettle();

      await t.enterText(find.byType(EditableText).last, '30');
      await t.tap(find.text('Abbrechen'));
      await t.pumpAndSettle();

      expect(inWeeklyTargetTile('Nicht festgelegt'), findsOneWidget);
      final hours = await container.read(weeklyTargetProvider.future);
      expect(hours, isNull);
    });

    testWidgets('delete button removes the target', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      // Pre-seed a value so the delete button appears.
      await db.settingsDao.set(weeklyTargetHoursKey, '25.0');

      final container = await pumpApp(t, db: db);
      await goToSettings(t);

      // Tile should already show the seeded value.
      expect(find.text('25 h pro Woche'), findsOneWidget);

      await t.tap(find.text('Wochenstunden (Soll)'));
      await t.pumpAndSettle();

      await t.tap(find.text('Löschen'));
      await t.pumpAndSettle();

      expect(inWeeklyTargetTile('Nicht festgelegt'), findsOneWidget);
      final hours = await container.read(weeklyTargetProvider.future);
      expect(hours, isNull);
    });
  });

  // ── Auswertung: Soll/Ist-Karte ─────────────────────────────────────────────

  group('Soll/Ist report card', () {
    Future<AppDatabase> seedWeekEntry(
      AppDatabase db, {
      required int durationHours,
    }) async {
      final cats = await db.categoryDao.getAll();
      final id = cats.first.id;
      // Monday this week at 08:00.
      final now = DateTime.now();
      final monday = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: now.weekday - 1));
      final start = monday.add(const Duration(hours: 8));
      await db.entryDao.insertEntry(
        TimeEntriesCompanion(
          categoryId: Value(id),
          startTime: Value(start),
          endTime: Value(start.add(Duration(hours: durationHours))),
          durationSeconds: Value(durationHours * 3600),
          entryType: const Value('manual'),
          isRunning: const Value(false),
        ),
      );
      return db;
    }

    Future<void> goToReports(WidgetTester tester) async {
      await tester.tap(find.byIcon(Icons.bar_chart));
      await tester.pumpAndSettle();
    }

    testWidgets('Soll/Ist card is NOT shown when no target is set', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await seedWeekEntry(db, durationHours: 10);
      await pumpApp(t, db: db);
      await goToReports(t);

      expect(find.text('Soll / Ist'), findsNothing);
    });

    testWidgets('Soll/Ist card shows progress when target is set', (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await db.settingsDao.set(weeklyTargetHoursKey, '20.0');
      await seedWeekEntry(db, durationHours: 10);
      await pumpApp(t, db: db);
      await goToReports(t);

      expect(find.text('Soll / Ist'), findsOneWidget);
      // 10h of 20h = 50%.
      expect(find.text('50%'), findsOneWidget);
      expect(find.textContaining('noch'), findsOneWidget);
    });

    testWidgets('Soll/Ist card shows "über dem Soll" when target is exceeded',
        (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await db.settingsDao.set(weeklyTargetHoursKey, '5.0');
      await seedWeekEntry(db, durationHours: 10);
      await pumpApp(t, db: db);
      await goToReports(t);

      expect(find.text('Soll / Ist'), findsOneWidget);
      expect(find.textContaining('über dem Soll'), findsOneWidget);
    });
  });
}
