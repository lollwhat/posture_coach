/// Words of Home and the routine builder (R4). Counts and dates only:
/// no streak, score or praise (NF-6).
library;

import 'package:coach_core/coach_core.dart';

import '../history/history_text.dart';
import '../routines/run_text.dart';

const _weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "Thursday", in local time.
String weekdayText(DateTime t) => _weekdayNames[t.toLocal().weekday - 1];

/// The full name of weekday [index], 0 for Monday.
String weekdayNameText(int index) => _weekdayNames[index];

/// "10 December · 2 sessions this week", in local time; with none, "10
/// December · No sessions yet this week" (D62).
String homeDateLineText(DateTime t, int sessions) {
  final l = t.toLocal();
  final count = sessions == 0
      ? 'No sessions yet'
      : countText(sessions, 'session');
  return '${l.day} ${_monthNames[l.month - 1]} · $count this week';
}

/// "Last done Tue 8 Dec", or "Last done today" when [t] falls on the same
/// local day as [now].
String lastDoneText(DateTime t, DateTime now) {
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final l = t.toLocal();
  final n = now.toLocal();
  if (l.year == n.year && l.month == n.month && l.day == n.day) {
    return 'Last done today';
  }
  return 'Last done ${weekdays[l.weekday - 1]} ${shortDateText(l)}';
}

/// "2 exercises · 3 sets": the routine's steps and the sets of all of them.
String routineSizeText(Routine routine) {
  final sets = routine.steps.fold(0, (n, s) => n + s.dose.sets);
  return '${countText(routine.steps.length, 'exercise')} · '
      '${countText(sets, 'set')}';
}

/// The exercises of a routine in a line: "Wall slide", "Wall slide, split
/// squat", "Wall slide, split squat and 2 more".
String routineExercisesText(List<String> names) {
  String lower(String n) =>
      n.isEmpty ? n : '${n[0].toLowerCase()}${n.substring(1)}';
  final shown = [
    for (final (i, n) in names.take(2).indexed) i == 0 ? n : lower(n),
  ];
  final more = names.length - shown.length;
  return more > 0 ? '${shown.join(', ')} and $more more' : shown.join(', ');
}
