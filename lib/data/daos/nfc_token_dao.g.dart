// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'nfc_token_dao.dart';

// ignore_for_file: type=lint
mixin _$NfcTokenDaoMixin on DatabaseAccessor<AppDatabase> {
  $CategoriesTable get categories => attachedDatabase.categories;
  $NfcTokensTable get nfcTokens => attachedDatabase.nfcTokens;
  NfcTokenDaoManager get managers => NfcTokenDaoManager(this);
}

class NfcTokenDaoManager {
  final _$NfcTokenDaoMixin _db;
  NfcTokenDaoManager(this._db);
  $$CategoriesTableTableManager get categories =>
      $$CategoriesTableTableManager(_db.attachedDatabase, _db.categories);
  $$NfcTokensTableTableManager get nfcTokens =>
      $$NfcTokensTableTableManager(_db.attachedDatabase, _db.nfcTokens);
}
