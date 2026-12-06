/// Text shared by History and home's "Last time" line: dates and rep
/// counts, as counts only (NF-6, D44).
library;

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "Fri 20 Nov 2026, 09:05", in local time.
String dateText(DateTime t) {
  final l = t.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${_weekdays[l.weekday - 1]} ${l.day} ${_months[l.month - 1]} '
      '${l.year}, ${two(l.hour)}:${two(l.minute)}';
}

/// "6 Dec", in local time: the date alone, for a line with little room.
String shortDateText(DateTime t) {
  final l = t.toLocal();
  return '${l.day} ${_months[l.month - 1]}';
}

/// "9 of 10 reps without a form cue", or "no reps counted" when [total] is
/// zero (a hold, or a run left before the first rep). Counts only (D44).
String repsWithoutCueText(int withoutCue, int total) => total == 0
    ? 'no reps counted'
    : '$withoutCue of $total ${total == 1 ? 'rep' : 'reps'} without a form cue';
