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

  /// Has seen the camera-privacy explanation (ON-3).
  final bool privacyAcknowledged;

  bool get isComplete =>
      disclaimerAccepted && adultConfirmed && privacyAcknowledged;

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
