import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/tokens.dart';
import '../onboarding/onboarding_controller.dart';

/// Privacy mode (D42, D43(h)): whether the live step covers the camera
/// picture so only the skeleton shows. The user's last choice, off until
/// they choose it, kept in the settings repository (M6) and reset by
/// delete-all. Kept for the whole app session, so set 2 of a run shows what
/// the user chose in set 1. The camera and pose detection run the same
/// either way.
final privacyModeProvider = AsyncNotifierProvider<PrivacyModeController, bool>(
  PrivacyModeController.new,
);

class PrivacyModeController extends AsyncNotifier<bool> {
  @override
  Future<bool> build() =>
      ref.read(settingsRepositoryProvider).loadPrivacyMode();

  /// Turns privacy mode [on] or off and stores the choice. If it cannot be
  /// stored, the choice still holds until the app closes. A tap while the
  /// stored choice is still loading waits for the load, so the load can
  /// never overwrite the tap.
  Future<void> set({required bool on}) async {
    try {
      await future;
    } on Object catch (_) {
      // Unreadable: the tap still decides.
    }
    state = AsyncData(on);
    try {
      await ref.read(settingsRepositoryProvider).savePrivacyMode(on);
    } on Object catch (e) {
      debugPrint('Privacy mode not saved: $e');
    }
  }
}

/// Whether the cover shows for privacy-mode state [value]. While the stored
/// choice is still loading, or if it cannot be read, the cover shows: the
/// safe direction (developer's decision, 6 Dec). The toggle still turns it
/// off.
bool privacyCoverShown(AsyncValue<bool> value) => switch (value) {
  AsyncData(:final value) => value,
  _ => true,
};

/// The privacy-mode toggle on the live step: "Skeleton only". On, it hides
/// the camera picture on screen; it says nothing more than that.
class PrivacyToggle extends StatelessWidget {
  const PrivacyToggle({super.key, required this.on, required this.onChanged});

  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final fg = on ? colors.camera : colors.onCamera;
    final shape = StadiumBorder(
      side: BorderSide(color: on ? colors.overlayLine : colors.onCamera),
    );
    return Semantics(
      toggled: on,
      hint: 'Hides the camera picture on screen',
      child: Material(
        // Opaque, so the label keeps its contrast over a bright picture.
        color: on ? colors.overlayLine : colors.camera,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: () => onChanged(!on),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Sizes.minTapTarget),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      on ? Icons.visibility_off : Icons.visibility,
                      size: 18,
                      color: fg,
                    ),
                  ),
                  const SizedBox(width: Spacing.xs),
                  Flexible(
                    child: Text(
                      'Skeleton only',
                      style: Theme.of(
                        context,
                      ).textTheme.labelLarge?.copyWith(color: fg),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
