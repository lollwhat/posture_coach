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
  return '${_weekdays[l.weekday - 1]} ${shortDateText(l)} ${l.year}, ${timeText(l)}';
}

String timeText(DateTime t) {
  final l = t.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(l.hour)}:${two(l.minute)}';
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

/// "Tue 8 Dec", in local time: a run's day in History's Routines view (R5).
String dayText(DateTime t) {
  final l = t.toLocal();
  return '${_weekdays[l.weekday - 1]} ${shortDateText(l)}';
}

/// A week's heading in History's Routines view (R5): "This week", "Last
/// week", else its Monday-to-Sunday range, "23 – 29 Nov" or, across a month
/// end, "26 Oct – 1 Nov". A week in another year than [now] adds the year:
/// "22 – 28 Dec 2025".
String weekHeadingText({
  required bool thisWeek,
  required bool lastWeek,
  required DateTime monday,
  required DateTime sunday,
  required DateTime now,
}) {
  if (thisWeek) return 'This week';
  if (lastWeek) return 'Last week';
  final start = monday.month == sunday.month
      ? '${monday.day}'
      : shortDateText(monday);
  final year = sunday.year == now.toLocal().year ? '' : ' ${sunday.year}';
  return '$start – ${shortDateText(sunday)}$year';
}

/// "0:40": minutes and seconds.
String clockText(Duration d) {
  final t = d.inSeconds;
  return '${t ~/ 60}:${(t % 60).toString().padLeft(2, '0')}';
}
