import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:lehrerzeit/data/database.dart';
import 'package:lehrerzeit/main.dart';

void main() {
  setUpAll(() => initializeDateFormatting('de_DE'));

  testWidgets('App boots and shows the Start tab', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [dbProvider.overrideWithValue(db)],
        child: const LehrerzeitApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('LehrerZeit'), findsOneWidget);
    expect(find.text('Starten'), findsOneWidget);
  });
}
