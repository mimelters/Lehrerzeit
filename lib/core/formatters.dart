import 'package:intl/intl.dart';

final _dayFmt = DateFormat('EEEE, d. MMMM', 'de_DE');
final _dateFmt = DateFormat('dd.MM.yyyy', 'de_DE');
final _timeFmt = DateFormat('HH:mm', 'de_DE');

String formatDayHeader(DateTime d) => _dayFmt.format(d);
String formatDate(DateTime d) => _dateFmt.format(d);
String formatTime(DateTime d) => _timeFmt.format(d);

String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  if (h > 0) return '${h}h ${m}min';
  return '${m}min';
}

String formatClock(Duration d) {
  final h = d.inHours.toString().padLeft(2, '0');
  final m = (d.inMinutes % 60).toString().padLeft(2, '0');
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$h:$m:$s';
}

/// Day key (midnight) used to group entries into day sections.
DateTime dayKey(DateTime d) => DateTime(d.year, d.month, d.day);
