import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/tokens.dart';
import '../../app/widgets/app_dialog.dart';
import '../coaching/privacy_mode.dart';
import '../onboarding/onboarding_controller.dart';
import '../voice/voice_providers.dart';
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
    ref.invalidate(voiceCommandsProvider);
    ref.invalidate(historyViewProvider);
    // Last: the router then leaves the current screen for the disclaimer.
    ref.read(onboardingControllerProvider.notifier).reset();
  },
);

/// Asks for confirmation, then deletes all the user's data. Shown from
/// About (HE-3; History until D62). A failed delete keeps everything and says so.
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

/// "Delete all my data" (HE-3): an underlined text button. On About, under
/// Privacy, since D62. The semibold label and thicker underline keep
/// solid ink pixels even at a single pixel per logical point.
class DeleteAllDataButton extends ConsumerWidget {
  const DeleteAllDataButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    return TextButton(
      key: const ValueKey('delete_all'),
      onPressed: () => confirmAndDeleteAllData(context, ref),
      style: TextButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size(Sizes.minTapTarget, Sizes.minTapTarget),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
      child: Text(
        'Delete all my data',
        style: theme.textTheme.labelLarge?.copyWith(
          color: ink,
          fontWeight: FontWeight.w600,
          decoration: TextDecoration.underline,
          decorationColor: ink,
          decorationThickness: 2.5,
        ),
      ),
    );
  }
}
