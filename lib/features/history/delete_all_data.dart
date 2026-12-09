import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/widgets/app_dialog.dart';
import '../coaching/privacy_mode.dart';
import '../onboarding/onboarding_controller.dart';
import 'history_providers.dart';
import 'history_view.dart';
import 'user_data_store.dart';

/// Deletes everything stored about the user and returns the app to the
/// start of onboarding (HE-3, NF-5). Throws if the store fails; nothing in
/// memory is reset then.
final deleteAllDataProvider = Provider<Future<void> Function()>(
  (ref) => () async {
    await deleteAllUserData(
      ref.read(userDataStoreProvider),
      ref.read(settingsRepositoryProvider),
    );
    ref.invalidate(exerciseEntriesProvider);
    ref.invalidate(savedRoutinesProvider);
    ref.invalidate(storedRunsProvider);
    ref.invalidate(privacyModeProvider);
    ref.invalidate(historyViewProvider);
    // Last: the router then leaves the current screen for the disclaimer.
    ref.read(onboardingControllerProvider.notifier).reset();
  },
);

/// Asks for confirmation, then deletes all the user's data. Shown from
/// History (HE-3). A failed delete keeps everything and says so.
Future<void> confirmAndDeleteAllData(
  BuildContext context,
  WidgetRef ref,
) async {
  final confirmed = await showAppDialog(
    context,
    title: 'Delete all your data?',
    message:
        'This removes your exercise history, your routines and your '
        'settings from this phone. It cannot be undone.',
    confirmLabel: 'Delete',
    primaryConfirm: true,
  );
  if (!confirmed) return;
  try {
    await ref.read(deleteAllDataProvider)();
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Your data couldn't be deleted. Please try again."),
        ),
      );
    }
  }
}
