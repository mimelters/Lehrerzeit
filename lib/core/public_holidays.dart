/// German public holidays for all 16 Bundesländer.
///
/// Holiday dates are computed per year. Easter-based holidays use the
/// anonymous Gregorian algorithm. Fixed-date holidays are straightforward.
/// Each Bundesland gets exactly the holidays that apply to it.
library;

enum Bundesland {
  bw('Baden-Württemberg'),
  by('Bayern'),
  be('Berlin'),
  bb('Brandenburg'),
  hb('Bremen'),
  hh('Hamburg'),
  he('Hessen'),
  mv('Mecklenburg-Vorpommern'),
  ni('Niedersachsen'),
  nw('Nordrhein-Westfalen'),
  rp('Rheinland-Pfalz'),
  sl('Saarland'),
  sn('Sachsen'),
  st('Sachsen-Anhalt'),
  sh('Schleswig-Holstein'),
  th('Thüringen');

  const Bundesland(this.label);
  final String label;
}

/// Returns the set of public holiday dates (as midnight-normalised [DateTime])
/// for [year] in [land].
Set<DateTime> publicHolidays(int year, Bundesland land) {
  final easter = _easterSunday(year);

  DateTime fixed(int month, int day) => DateTime(year, month, day);
  DateTime rel(int offset) =>
      DateTime(easter.year, easter.month, easter.day + offset);

  // Nationwide holidays.
  final days = <DateTime>{
    fixed(1, 1), // Neujahr
    rel(-2), // Karfreitag
    rel(0), // Ostersonntag  (not a legal holiday everywhere but kept for completeness)
    rel(1), // Ostermontag
    fixed(5, 1), // Tag der Arbeit
    rel(39), // Christi Himmelfahrt
    rel(49), // Pfingstsonntag
    rel(50), // Pfingstmontag
    fixed(10, 3), // Tag der Deutschen Einheit
    fixed(12, 25), // 1. Weihnachtstag
    fixed(12, 26), // 2. Weihnachtstag
  };

  // State-specific additions.
  switch (land) {
    case Bundesland.bw:
      days.addAll([fixed(1, 6), rel(60), fixed(11, 1)]);
    case Bundesland.by:
      days.addAll([
        fixed(1, 6),
        rel(60),
        fixed(8, 15),
        fixed(11, 1),
        fixed(12, 8),
      ]);
    case Bundesland.be:
      days.add(fixed(3, 8)); // Internationaler Frauentag
    case Bundesland.bb:
      days.addAll([fixed(3, 8), fixed(10, 31)]);
    case Bundesland.hb:
      days.add(fixed(10, 31));
    case Bundesland.hh:
      days.add(fixed(10, 31));
    case Bundesland.he:
      days.add(rel(60)); // Fronleichnam
    case Bundesland.mv:
      days.add(fixed(10, 31));
    case Bundesland.ni:
      days.add(fixed(10, 31));
    case Bundesland.nw:
      days.addAll([rel(60), fixed(11, 1)]);
    case Bundesland.rp:
      days.addAll([rel(60), fixed(11, 1)]);
    case Bundesland.sl:
      days.addAll([rel(60), fixed(8, 15), fixed(11, 1)]);
    case Bundesland.sn:
      days.addAll([fixed(10, 31), fixed(11, 20)]); // Buß- und Bettag
    case Bundesland.st:
      days.addAll([fixed(1, 6), fixed(10, 31)]);
    case Bundesland.sh:
      days.add(fixed(10, 31));
    case Bundesland.th:
      days.addAll([fixed(9, 20), fixed(10, 31)]); // Weltkindertag
  }

  return days;
}

/// Counts how many public holidays in [land] fall on a weekday (Mon–Fri)
/// between [start] inclusive and [end] exclusive.
int workdayHolidayCount(DateTime start, DateTime end, Bundesland land) {
  int count = 0;
  final years = {start.year, end.year};
  for (final y in years) {
    for (final h in publicHolidays(y, land)) {
      if (!h.isBefore(start) && h.isBefore(end) && h.weekday <= 5) {
        count++;
      }
    }
  }
  return count;
}

/// Anonymous Gregorian algorithm for Easter Sunday.
DateTime _easterSunday(int year) {
  final a = year % 19;
  final b = year ~/ 100;
  final c = year % 100;
  final d = b ~/ 4;
  final e = b % 4;
  final f = (b + 8) ~/ 25;
  final g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30;
  final i = c ~/ 4;
  final k = c % 4;
  final l = (32 + 2 * e + 2 * i - h - k) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final month = (h + l - 7 * m + 114) ~/ 31;
  final day = ((h + l - 7 * m + 114) % 31) + 1;
  return DateTime(year, month, day);
}
