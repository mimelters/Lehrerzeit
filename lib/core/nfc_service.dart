import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';
import 'package:nfc_manager/nfc_manager_ios.dart';

import '../data/database.dart';
import '../viewmodels/timer_viewmodel.dart';

String uidToHex(Uint8List bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(':');

Uint8List? _extractUid(NfcTag tag) {
  final android = NfcTagAndroid.from(tag);
  if (android != null) return android.id;
  final mifare = MiFareIos.from(tag);
  if (mifare != null) return mifare.identifier;
  final iso7816 = Iso7816Ios.from(tag);
  if (iso7816 != null) return iso7816.identifier;
  return null;
}

class NfcService {
  final Ref _ref;
  NfcService(this._ref);

  AppDatabase get _db => _ref.read(dbProvider);

  Future<NfcAvailability> checkAvailability() =>
      NfcManager.instance.checkAvailability();

  /// Start listening for NFC tags to control the timer (toggle start/stop).
  Future<void> startTimerSession() async {
    await NfcManager.instance.startSession(
      pollingOptions: {NfcPollingOption.iso14443, NfcPollingOption.iso15693},
      alertMessageIos: 'NFC-Tag an iPhone halten',
      invalidateAfterFirstReadIos: false,
      onDiscovered: (tag) async {
        final uidBytes = _extractUid(tag);
        if (uidBytes == null) return;
        final uid = uidToHex(uidBytes);
        final token = await _db.nfcTokenDao.findByUid(uid);
        if (token == null) return;

        final category = await (_db.select(_db.categories)
              ..where((c) => c.id.equals(token.categoryId)))
            .getSingleOrNull();
        if (category == null) return;

        final timer = _ref.read(timerProvider);
        if (timer.isRunning &&
            timer.runningEntry?.categoryId == token.categoryId) {
          await _ref.read(timerProvider.notifier).stop();
        } else {
          await _ref.read(timerProvider.notifier).start(category);
        }
      },
    );
  }

  Future<void> stopTimerSession() async {
    await NfcManager.instance.stopSession();
  }

  /// One-shot scan that returns the UID of the next tag presented.
  /// Used when registering a new token in settings.
  Future<String> scanOneUid() {
    final completer = _ScanCompleter();
    NfcManager.instance.startSession(
      pollingOptions: {NfcPollingOption.iso14443, NfcPollingOption.iso15693},
      alertMessageIos: 'Tag zum Registrieren halten',
      onDiscovered: (tag) async {
        final uidBytes = _extractUid(tag);
        final uid = uidBytes != null ? uidToHex(uidBytes) : null;
        await NfcManager.instance.stopSession(
          alertMessageIos: uid != null ? 'Tag erkannt!' : null,
          errorMessageIos: uid == null ? 'Tag nicht erkannt' : null,
        );
        if (uid != null) {
          completer.complete(uid);
        } else {
          completer.completeError('Tag nicht lesbar');
        }
      },
      onSessionErrorIos: (error) {
        completer.completeError(error.message);
      },
    );
    return completer.future;
  }
}

class _ScanCompleter {
  bool _done = false;
  final _c = Completer<String>();

  Future<String> get future => _c.future;

  void complete(String uid) {
    if (!_done) {
      _done = true;
      _c.complete(uid);
    }
  }

  void completeError(Object e) {
    if (!_done) {
      _done = true;
      _c.completeError(e);
    }
  }
}

final nfcServiceProvider = Provider<NfcService>((ref) => NfcService(ref));

final nfcTokensProvider = StreamProvider<List<NfcToken>>((ref) {
  return ref.watch(dbProvider).nfcTokenDao.watchAll();
});

final nfcAvailableProvider = FutureProvider<bool>((ref) async {
  final avail = await NfcManager.instance.checkAvailability();
  return avail == NfcAvailability.enabled;
});
