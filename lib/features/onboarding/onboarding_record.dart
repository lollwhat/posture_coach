/// What the user has agreed to during onboarding. Stored on the device so it
/// survives a restart (ON-1).
final class OnboardingRecord {
  const OnboardingRecord({
    this.disclaimerAccepted = false,
    this.adultConfirmed = false,
    this.privacyAcknowledged = false,
  });

  /// Accepted that the app is not diagnosis or treatment (ON-1).
  final bool disclaimerAccepted;

  /// Confirmed being 18 or older (ON-2).
  final bool adultConfirmed;

  /// Has seen the camera-privacy explanation (ON-3). Not part of
  /// onboarding since D28: it is shown just before the first camera
  /// permission request, when the user first starts an exercise.
  final bool privacyAcknowledged;

  /// Onboarding is done: the disclaimer accepted and 18 or older confirmed
  /// (ON-1, ON-2, on one page since D28).
  bool get isComplete => disclaimerAccepted && adultConfirmed;

  OnboardingRecord copyWith({
    bool? disclaimerAccepted,
    bool? adultConfirmed,
    bool? privacyAcknowledged,
  }) => OnboardingRecord(
    disclaimerAccepted: disclaimerAccepted ?? this.disclaimerAccepted,
    adultConfirmed: adultConfirmed ?? this.adultConfirmed,
    privacyAcknowledged: privacyAcknowledged ?? this.privacyAcknowledged,
  );

  @override
  bool operator ==(Object other) =>
      other is OnboardingRecord &&
      other.disclaimerAccepted == disclaimerAccepted &&
      other.adultConfirmed == adultConfirmed &&
      other.privacyAcknowledged == privacyAcknowledged;

  @override
  int get hashCode =>
      Object.hash(disclaimerAccepted, adultConfirmed, privacyAcknowledged);
}
