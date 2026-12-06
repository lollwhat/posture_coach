import 'package:coach_core/coach_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../history/history_providers.dart';

/// What home's "Last time" line says for an exercise (HO-1): its latest
/// stored entry, in any state, as [LastTime]; null if it has none yet. Read
/// from [exerciseEntriesProvider], so saving a run and "Delete all my data"
/// (which both invalidate that) update it with no invalidation of its own.
final lastTimeProvider = Provider.family<AsyncValue<LastTime?>, String>(
  (ref, exerciseId) => ref
      .watch(exerciseEntriesProvider)
      .whenData((entries) => lastTimeFor(exerciseId, entries)),
);
