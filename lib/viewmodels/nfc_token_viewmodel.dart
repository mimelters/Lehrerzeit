import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';

class NfcTokenWithCategory {
  final NfcToken token;
  final Category category;
  const NfcTokenWithCategory(this.token, this.category);
}

class NfcTokenViewModel
    extends AsyncNotifier<List<NfcTokenWithCategory>> {
  AppDatabase get _db => ref.read(dbProvider);

  @override
  Future<List<NfcTokenWithCategory>> build() async {
    // Re-build when tokens change.
    final raw = await ref.watch(
      StreamProvider<List<NfcToken>>((ref) =>
          ref.watch(dbProvider).nfcTokenDao.watchAll()).future,
    );
    final result = <NfcTokenWithCategory>[];
    for (final t in raw) {
      final cat = await (_db.select(_db.categories)
            ..where((c) => c.id.equals(t.categoryId)))
          .getSingleOrNull();
      if (cat != null) result.add(NfcTokenWithCategory(t, cat));
    }
    return result;
  }

  Future<void> register(String uid, int categoryId, String? label) async {
    await _db.nfcTokenDao.upsert(NfcTokensCompanion(
      uid: Value(uid),
      categoryId: Value(categoryId),
      label: Value(label),
    ));
    ref.invalidateSelf();
  }

  Future<void> delete(String uid) async {
    await _db.nfcTokenDao.deleteByUid(uid);
    ref.invalidateSelf();
  }
}

final nfcTokenViewModelProvider =
    AsyncNotifierProvider<NfcTokenViewModel, List<NfcTokenWithCategory>>(
  NfcTokenViewModel.new,
);
