import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../onboarding/onboarding_controller.dart';
import 'history_view_kind.dart';

export 'history_view_kind.dart';

/// The History view the user chose last (R5): a display setting only,
/// kept in the settings repository between launches (developer's decision,
/// R5) and reset to Routines by delete-all.
final historyViewProvider =
    AsyncNotifierProvider<HistoryViewController, HistoryView>(
      HistoryViewController.new,
    );

class HistoryViewController extends AsyncNotifier<HistoryView> {
  @override
  Future<HistoryView> build() =>
      ref.read(settingsRepositoryProvider).loadHistoryView();

  /// Shows [view] and stores the choice. If it cannot be stored, the choice
  /// still holds until the app closes. A tap while the stored choice is
  /// loading waits for the load, so the load never overwrites the tap.
  Future<void> select(HistoryView view) async {
    try {
      await future;
    } on Object catch (_) {
      // Unreadable: the tap still decides.
    }
    state = AsyncData(view);
    try {
      await ref.read(settingsRepositoryProvider).saveHistoryView(view);
    } on Object catch (e) {
      debugPrint('History view not saved: $e');
    }
  }
}
