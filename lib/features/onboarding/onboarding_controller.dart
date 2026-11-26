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

/// Onboarding progress: the stored [record], plus whether the user said they
/// are under 18 in this run of the app.
final class OnboardingState {
  const OnboardingState({required this.record, this.underAge = false});

  final OnboardingRecord record;

  /// The user selected "under 18" (ON-2). Onboarding has ended; nothing else
  /// is reachable until the app is restarted. Not stored.
  final bool underAge;

  bool get isComplete => !underAge && record.isComplete;
}

/// Records each onboarding step and stores it. The router decides which
/// screen follows from the state alone (ON-1).
final class OnboardingController extends Notifier<OnboardingState> {
  @override
  OnboardingState build() =>
      OnboardingState(record: ref.watch(initialOnboardingProvider));

  /// The welcome page's one tap (D28): accepts the disclaimer (ON-1) and
  /// confirms 18 or older (ON-2) together.
  Future<void> acceptAsAdult() async {
    if (state.underAge) return;
    await _update(
      state.record.copyWith(disclaimerAccepted: true, adultConfirmed: true),
    );
  }

  void declareUnderAge() {
    state = OnboardingState(record: state.record, underAge: true);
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
    if (state.underAge) return;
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
