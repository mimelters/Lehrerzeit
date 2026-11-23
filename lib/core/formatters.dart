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

/// Formats a decimal hours value German-style, e.g. 25.5 → "25,5 h",
/// 40.0 → "40 h". Trailing ",0" is dropped.
String formatHours(double hours) {
  final rounded = (hours * 10).round() / 10;
  final isWhole = rounded == rounded.roundToDouble();
  final text = isWhole
      ? rounded.toStringAsFixed(0)
      : rounded.toStringAsFixed(1).replaceAll('.', ',');
  return '$text h';
}

/// Parses German or English decimal input ("25,5" or "25.5") into hours.
/// Returns `null` for blank or unparseable input.
double? parseHours(String raw) {
  final cleaned = raw.trim().replaceAll(',', '.');
  if (cleaned.isEmpty) return null;
  return double.tryParse(cleaned);
}
