import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../coaching/privacy_mode.dart';
import '../exercise/set_offer.dart';
import '../onboarding/onboarding_controller.dart';
import 'history_providers.dart';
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
    ref.invalidate(exerciseSetLevelProvider);
    ref.invalidate(exerciseSetOfferProvider);
    ref.invalidate(privacyModeProvider);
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
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Delete all your data?'),
      content: const Text(
        'This removes your exercise history, your set choices and your '
        'settings from this phone. It cannot be undone.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('confirm_delete_all'),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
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
