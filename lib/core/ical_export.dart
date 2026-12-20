import 'dart:io';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/database.dart';

class ICalExportService {
  final AppDatabase _db;
  ICalExportService(this._db);

  Future<String> exportEntries({Rect? sharePositionOrigin}) async {
    final entries = await _db.entryDao.watchCompletedWithCategory().first;

    final buf = StringBuffer();
    buf.writeln('BEGIN:VCALENDAR');
    buf.writeln('VERSION:2.0');
    buf.writeln('PRODID:-//Time Tracking//Time Tracking//DE');
    buf.writeln('CALSCALE:GREGORIAN');
    buf.writeln('METHOD:PUBLISH');

    for (final e in entries) {
      final start = e.entry.startTime;
      final end = e.entry.endTime;
      if (end == null) continue;

      final uid =
          '${start.millisecondsSinceEpoch}-${e.entry.id}@timetracking';
      final task = e.task;
      final summary = _escape(task == null
          ? e.category.name
          : '${e.category.name}: ${task.name}');
      final description = e.entry.note != null && e.entry.note!.isNotEmpty
          ? 'DESCRIPTION:${_escape(e.entry.note!)}\r\n'
          : '';

      buf.write('BEGIN:VEVENT\r\n');
      buf.write('UID:$uid\r\n');
      buf.write('DTSTAMP:${_fmt(start.toUtc())}\r\n');
      buf.write('SEQUENCE:0\r\n');
      buf.write('DTSTART:${_fmt(start.toUtc())}\r\n');
      buf.write('DTEND:${_fmt(end.toUtc())}\r\n');
      buf.write('SUMMARY:$summary\r\n');
      buf.write(description);
      buf.write('END:VEVENT\r\n');
    }

    buf.writeln('END:VCALENDAR');

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/timetracking_export.ics');
    await file.writeAsString(buf.toString());

    final result = await Share.shareXFiles(
      [XFile(file.path, mimeType: 'text/calendar')],
      subject: 'Time Tracking Kalender-Export',
      sharePositionOrigin: sharePositionOrigin,
    );

    if (result.status == ShareResultStatus.dismissed) return 'dismissed';
    return 'shared';
  }

  // Format DateTime to iCal basic format: 20240101T083000Z
  String _fmt(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}'
      '${dt.month.toString().padLeft(2, '0')}'
      '${dt.day.toString().padLeft(2, '0')}T'
      '${dt.hour.toString().padLeft(2, '0')}'
      '${dt.minute.toString().padLeft(2, '0')}'
      '${dt.second.toString().padLeft(2, '0')}Z';

  String _escape(String s) => s
      .replaceAll('\\', '\\\\')
      .replaceAll(';', '\\;')
      .replaceAll(',', '\\,')
      .replaceAll('\n', '\\n');
}

final icalExportProvider = Provider<ICalExportService>((ref) {
  return ICalExportService(ref.watch(dbProvider));
});
