import 'package:drift/drift.dart';

import 'categories.dart';

class NfcTokens extends Table {
  // Hex-encoded UID bytes, e.g. "04:AB:12:34"
  TextColumn get uid => text()();
  IntColumn get categoryId =>
      integer().references(Categories, #id, onDelete: KeyAction.cascade)();
  TextColumn get label => text().nullable()();

  @override
  Set<Column> get primaryKey => {uid};
}
