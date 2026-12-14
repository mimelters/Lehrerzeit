import 'package:drift/drift.dart';

enum AbsenceType { sick, vacation, other }

class AbsenceDays extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get date => dateTime()();
  TextColumn get absenceType =>
      text().withDefault(const Constant('sick'))();
  TextColumn get note => text().nullable()();
}
