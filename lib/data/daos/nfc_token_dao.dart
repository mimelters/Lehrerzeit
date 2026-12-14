import 'package:drift/drift.dart';

import '../database.dart';
import '../models/nfc_tokens.dart';

part 'nfc_token_dao.g.dart';

@DriftAccessor(tables: [NfcTokens])
class NfcTokenDao extends DatabaseAccessor<AppDatabase>
    with _$NfcTokenDaoMixin {
  NfcTokenDao(super.db);

  Stream<List<NfcToken>> watchAll() =>
      (select(nfcTokens)..orderBy([(t) => OrderingTerm.asc(t.uid)])).watch();

  Future<NfcToken?> findByUid(String uid) =>
      (select(nfcTokens)..where((t) => t.uid.equals(uid))).getSingleOrNull();

  Future<void> upsert(NfcTokensCompanion token) =>
      into(nfcTokens).insertOnConflictUpdate(token);

  Future<int> deleteByUid(String uid) =>
      (delete(nfcTokens)..where((t) => t.uid.equals(uid))).go();
}
