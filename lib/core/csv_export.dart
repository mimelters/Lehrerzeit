import 'dart:io';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/formatters.dart';
import '../data/database.dart';

class CsvExportService {
  final AppDatabase _db;
  CsvExportService(this._db);

  /// All bookings and absences as CSV text.
  Future<String> buildCsv() async {
    final entries = await _db.entryDao.watchCompletedWithCategory().first;
    final absences = await _db.absenceDao.watchAll().first;

    // The byte order mark makes Excel read the file as UTF-8; without it,
    // umlauts are garbled.
    final buf = StringBuffer('\uFEFF');
    buf.writeln('Typ;Datum;Beginn;Ende;Dauer (min);Kategorie;Notiz;Aufgabe');

    for (final e in entries) {
      final date = formatDate(e.entry.startTime);
      final start = formatTime(e.entry.startTime);
      final end = e.entry.endTime != null ? formatTime(e.entry.endTime!) : '';
      final mins = (e.entry.durationSeconds ?? 0) ~/ 60;
      final cat = _escape(e.category.name);
      final note = _escape(e.entry.note ?? '');
      final task = _escape(e.task?.name ?? '');
      buf.writeln('Zeiteintrag;$date;$start;$end;$mins;$cat;$note;$task');
    }

    for (final a in absences) {
      final date = formatDate(a.date);
      final type = _absenceLabel(a.absenceType);
      final note = _escape(a.note ?? '');
      buf.writeln('Abwesenheit;$date;;;;$type;$note;');
    }

    return buf.toString();
  }

  Future<String> exportEntries({Rect? sharePositionOrigin}) async {
    final csv = await buildCsv();
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/timetracking_export.csv');
    await file.writeAsString(csv);

    final result = await Share.shareXFiles(
      [XFile(file.path, mimeType: 'text/csv')],
      subject: 'Time Tracking Export',
      sharePositionOrigin: sharePositionOrigin,
    );

    if (result.status == ShareResultStatus.dismissed) {
      return 'dismissed';
    }
    return 'shared';
  }

  String _escape(String s) {
    if (s.contains(';') || s.contains('"') || s.contains('\n')) {
      return '"${s.replaceAll('"', '""')}"';
    }
    return s;
  }

  String _absenceLabel(String type) {
    switch (type) {
      case 'sick':
        return 'Krank';
      case 'vacation':
        return 'Urlaub';
      default:
        return 'Sonstiges';
    }
  }
}

final csvExportProvider = Provider<CsvExportService>((ref) {
  return CsvExportService(ref.watch(dbProvider));
});
