// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'absence_dao.dart';

// ignore_for_file: type=lint
mixin _$AbsenceDaoMixin on DatabaseAccessor<AppDatabase> {
  $AbsenceDaysTable get absenceDays => attachedDatabase.absenceDays;
  AbsenceDaoManager get managers => AbsenceDaoManager(this);
}

class AbsenceDaoManager {
  final _$AbsenceDaoMixin _db;
  AbsenceDaoManager(this._db);
  $$AbsenceDaysTableTableManager get absenceDays =>
      $$AbsenceDaysTableTableManager(_db.attachedDatabase, _db.absenceDays);
}
