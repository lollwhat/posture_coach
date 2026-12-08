import '../coaching/coaching_session.dart';
import '../coaching/exercise.dart';
import '../coaching/measurement.dart';
import '../coaching/movement.dart';
import '../fixtures/dataset_source.dart';
import '../fixtures/pose_fixture.dart';

/// A rep the app counted, with the span of time it covered.
///
/// [start] is the first frame of the rep's excursion from the top: the most
/// recent frame whose phase left `top` (or `waiting`) before the rep
/// completed. [end] is the frame that completed it
/// ([RepResult.completedAt]), which can come a few frames after the phase
/// is back at `top` when the rep waits for the minimum excursion.
final class AppRep {
  AppRep({required this.number, required this.start, required this.end}) {
    if (end < start) {
      throw ArgumentError('AppRep $number ends at $end, before $start');
    }
  }

  /// 1-based count in the app.
  final int number;
  final Duration start;
  final Duration end;

  @override
  String toString() =>
      'AppRep(#$number ${start.inMilliseconds}–'
      '${end.inMilliseconds} ms)';
}

/// Tracks when each counted rep began, frame by frame, from the phases a
/// [CoachingSession] reports.
final class RepSpanTracker {
  Duration? _excursionStart;
  bool _atTop = true;
  final List<AppRep> _reps = [];

  /// Counted reps so far, in order.
  List<AppRep> get reps => List.unmodifiable(_reps);

  /// Feeds one frame's result; returns the [AppRep] it completed, if any.
  AppRep? add(FrameResult r) {
    final atTop =
        r.phase == MovementPhase.top || r.phase == MovementPhase.waiting;
    if (_atTop && !atTop) _excursionStart = r.timestamp;
    _atTop = atTop;
    if (r.completedRep case final rep?) {
      final done = AppRep(
        number: rep.number,
        start: _excursionStart ?? rep.completedAt,
        end: rep.completedAt,
      );
      _reps.add(done);
      return done;
    }
    return null;
  }
}

/// Runs [exercise] over [fixture] with the app's own [CoachingSession] and
/// returns the reps it counted with their spans.
List<AppRep> countAppReps({
  required ExerciseDefinition exercise,
  required PoseFixture fixture,
  Side? nearSide,
}) {
  final session = CoachingSession(
    exercise: exercise,
    nearSide: nearSide ?? exercise.setup.nearSide,
  );
  final tracker = RepSpanTracker();
  for (final f in fixture.frames) {
    tracker.add(session.addFrame(f));
  }
  return tracker.reps;
}

/// Where an app rep with no matching labelled rep lies.
enum UnmatchedAppRep {
  /// It overlaps a labelled rep that was matched to another app rep (the
  /// app split one rep into two), or it lies in time where no rep was
  /// excluded: the app counted a rep that is not there.
  extra,

  /// It lies wholly in a gap between labelled reps that holds an excluded
  /// rep (pre-registration section 4, amended 8 Dec): the person did a rep
  /// there, but it has no label. Not counted as extra. At most as many app
  /// reps per gap as the gap holds excluded reps; any more are extra.
  inExcludedRep,
}

/// The result of [matchReps] for one recording (sprint module D5).
final class RepMatching {
  RepMatching._({
    required this.appReps,
    required this.labelled,
    required Map<int, int> pairs,
    required Map<int, UnmatchedAppRep> unmatchedApp,
    required List<int> multiOverlap,
  }) : pairs = Map.unmodifiable(pairs),
       unmatchedApp = Map.unmodifiable(unmatchedApp),
       multiOverlap = List.unmodifiable(multiOverlap);

  final List<AppRep> appReps;
  final List<LabelledRep> labelled;

  /// Index in [labelled] → index in [appReps], for every matched pair.
  final Map<int, int> pairs;

  /// Index in [appReps] → where it lies, for every app rep not in [pairs].
  final Map<int, UnmatchedAppRep> unmatchedApp;

  /// Indexes in [labelled] of reps that overlap more than one app rep, or
  /// whose matched app rep overlaps more than one labelled rep. The overlap
  /// rule decided these; they are listed so they can be checked by eye.
  final List<int> multiOverlap;

  /// Indexes in [labelled] with no app rep.
  List<int> get missed => [
    for (var i = 0; i < labelled.length; i++)
      if (!pairs.containsKey(i)) i,
  ];

  int get extra =>
      unmatchedApp.values.where((u) => u == UnmatchedAppRep.extra).length;

  int get inExcludedRep => unmatchedApp.values
      .where((u) => u == UnmatchedAppRep.inExcludedRep)
      .length;

  /// App reps outside excluded reps' time: matched plus [extra]. This is
  /// the count compared with the labelled count (pre-registration
  /// section 7).
  int get countedOutsideExcluded => pairs.length + extra;

  /// Why matching failed, or `null` if it did not. Matching fails when there
  /// are labelled reps but no app rep overlaps any of them, or there are no
  /// labelled reps at all. A failed recording is listed and left out of the
  /// cue figures, never guessed at.
  String? get failure {
    if (labelled.isEmpty) return 'no labelled reps';
    if (pairs.isEmpty) {
      return appReps.isEmpty
          ? 'the app counted no reps'
          : 'no counted rep overlaps a labelled rep';
    }
    return null;
  }

  bool get failed => failure != null;
}

Duration _overlap(AppRep a, LabelledRep l) {
  final s = a.start > l.start ? a.start : l.start;
  final e = a.end < l.end ? a.end : l.end;
  return e > s ? e - s : Duration.zero;
}

/// Matches the app's counted reps to a dataset's labelled reps by time
/// overlap, not by position (sprint module D5).
///
/// The rule, fixed before any dataset outcome was looked at:
///
/// 1. Pairs are made one-to-one, largest overlap first: take the
///    overlapping (labelled rep, app rep) pair with the longest overlap,
///    remove both, repeat. Overlap is the length of the intersection of the
///    two spans; a tie goes to the earlier labelled rep, then the earlier app
///    rep. Both lists are in time order without overlaps, so pairs never
///    cross.
/// 2. A labelled rep with no pair is **missed**.
/// 3. An app rep with no pair is **extra**, unless it overlaps no labelled
///    rep and lies wholly in a gap that holds an [excluded] rep (by the
///    dataset's repetition numbers), in which case it is
///    [UnmatchedAppRep.inExcludedRep] and not counted as extra. A gap
///    discounts at most as many app reps (the earliest) as it holds
///    excluded reps.
RepMatching matchReps(
  List<AppRep> appReps,
  List<LabelledRep> labelled, {
  List<ExcludedRep> excluded = const [],
}) {
  // Every overlapping (labelled, app) pair, largest overlap first; ties go
  // to the earlier labelled rep, then the earlier app rep.
  final candidates =
      <(int, int, Duration)>[
        for (var li = 0; li < labelled.length; li++)
          for (var ai = 0; ai < appReps.length; ai++)
            if (_overlap(appReps[ai], labelled[li]) case final o
                when o > Duration.zero)
              (li, ai, o),
      ]..sort((x, y) {
        final byOverlap = y.$3.compareTo(x.$3);
        if (byOverlap != 0) return byOverlap;
        final byLabel = x.$1.compareTo(y.$1);
        return byLabel != 0 ? byLabel : x.$2.compareTo(y.$2);
      });
  final pairs = <int, int>{};
  final usedApp = <int>{};
  for (final (li, ai, _) in candidates) {
    if (pairs.containsKey(li) || usedApp.contains(ai)) continue;
    pairs[li] = ai;
    usedApp.add(ai);
  }

  bool overlapsAny(AppRep a) =>
      labelled.any((l) => _overlap(a, l) > Duration.zero);

  // The gap an app rep lies in, as the repetition numbers of the labelled
  // reps on either side (0 before the first, null after the last), and how
  // many excluded reps it holds.
  (int, int?) gapOf(AppRep a) => (
    labelled.lastWhereOrNull((l) => l.end <= a.start)?.repetition ?? 0,
    labelled.firstWhereOrNull((l) => l.start >= a.end)?.repetition,
  );
  int excludedIn((int, int?) gap) => excluded
      .where(
        (e) =>
            e.repetition > gap.$1 && (gap.$2 == null || e.repetition < gap.$2!),
      )
      .length;

  // In time order, at most as many app reps per gap as it holds excluded
  // reps are discounted; any more there are extra.
  final paired = pairs.values.toSet();
  final discounted = <(int, int?), int>{};
  final unmatched = <int, UnmatchedAppRep>{};
  for (var ai = 0; ai < appReps.length; ai++) {
    if (paired.contains(ai)) continue;
    var kind = UnmatchedAppRep.extra;
    if (!overlapsAny(appReps[ai])) {
      final gap = gapOf(appReps[ai]);
      final used = discounted[gap] ?? 0;
      if (used < excludedIn(gap)) {
        discounted[gap] = used + 1;
        kind = UnmatchedAppRep.inExcludedRep;
      }
    }
    unmatched[ai] = kind;
  }

  final multi = <int>[
    for (var li = 0; li < labelled.length; li++)
      if (appReps
                  .where((a) => _overlap(a, labelled[li]) > Duration.zero)
                  .length >
              1 ||
          (pairs[li] != null &&
              labelled
                      .where(
                        (l) => _overlap(appReps[pairs[li]!], l) > Duration.zero,
                      )
                      .length >
                  1))
        li,
  ];

  return RepMatching._(
    appReps: List.unmodifiable(appReps),
    labelled: List.unmodifiable(labelled),
    pairs: pairs,
    unmatchedApp: unmatched,
    multiOverlap: multi,
  );
}

extension<T> on List<T> {
  T? lastWhereOrNull(bool Function(T) test) {
    for (var i = length - 1; i >= 0; i--) {
      if (test(this[i])) return this[i];
    }
    return null;
  }

  T? firstWhereOrNull(bool Function(T) test) {
    for (final e in this) {
      if (test(e)) return e;
    }
    return null;
  }
}
