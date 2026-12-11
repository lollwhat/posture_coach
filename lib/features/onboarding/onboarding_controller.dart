import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'onboarding_record.dart';
import 'settings_repository.dart';

/// Where settings are stored. Overridden at start-up with the device store.
final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => throw UnimplementedError('settingsRepositoryProvider not set'),
);

/// The record read from storage before the first frame. Overridden at
/// start-up; the default is "nothing accepted".
final initialOnboardingProvider = Provider<OnboardingRecord>(
  (ref) => const OnboardingRecord(),
);

/// Onboarding progress: the stored [record].
final class OnboardingState {
  const OnboardingState({required this.record});

  final OnboardingRecord record;

  /// The disclaimer was accepted (ON-1).
  bool get isComplete => record.isComplete;

  /// The first-run intro shows before anything else (D62): the disclaimer
  /// is accepted and the intro not yet finished or skipped.
  bool get showIntro => record.isComplete && record.introDue;
}

/// Records each onboarding step and stores it. The router decides which
/// screen follows from the state alone (ON-1).
final class OnboardingController extends Notifier<OnboardingState> {
  @override
  OnboardingState build() =>
      OnboardingState(record: ref.watch(initialOnboardingProvider));

  /// "I understand" on the disclaimer (ON-1, D43(g)). The first-run intro
  /// follows (D62).
  Future<void> acceptDisclaimer() =>
      _update(state.record.copyWith(disclaimerAccepted: true, introDue: true));

  /// The first-run intro was finished or skipped (D62): it is not shown
  /// again until the data is deleted.
  Future<void> finishIntro() async {
    if (!state.record.introDue) return;
    await _update(state.record.copyWith(introDue: false));
  }

  /// The camera-privacy explanation was seen (ON-3). Shown once, before the
  /// first camera permission request (D28); only after onboarding.
  Future<void> acknowledgePrivacy() async {
    if (!state.isComplete) return;
    await _update(state.record.copyWith(privacyAcknowledged: true));
  }

  /// Back to nothing accepted, after the user deleted their data (HE-3).
  /// The stored record is cleared by the caller.
  void reset() => state = const OnboardingState(record: OnboardingRecord());

  Future<void> _update(OnboardingRecord record) async {
    state = OnboardingState(record: record);
    try {
      await ref.read(settingsRepositoryProvider).saveOnboarding(record);
    } on Exception {
      // Not stored: the user is asked again on the next launch, which is the
      // safe direction. This run continues with the in-memory acceptance.
    }
  }
}

final onboardingControllerProvider =
    NotifierProvider<OnboardingController, OnboardingState>(
      OnboardingController.new,
    );
