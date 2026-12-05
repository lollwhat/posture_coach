/// What the user has agreed to during onboarding. Stored on the device so it
/// survives a restart (ON-1).
final class OnboardingRecord {
  const OnboardingRecord({
    this.disclaimerAccepted = false,
    this.privacyAcknowledged = false,
  });

  /// Accepted the disclaimer: the app does not diagnose or treat, and its
  /// safety advice (ON-1, D43(g)).
  final bool disclaimerAccepted;

  /// Has seen the camera-privacy explanation (ON-3). Not part of
  /// onboarding since D28: it is shown just before the first camera
  /// permission request, when the user first starts an exercise.
  final bool privacyAcknowledged;

  /// Onboarding is done: the disclaimer accepted (ON-1). There is no age
  /// check since D43(d).
  bool get isComplete => disclaimerAccepted;

  OnboardingRecord copyWith({
    bool? disclaimerAccepted,
    bool? privacyAcknowledged,
  }) => OnboardingRecord(
    disclaimerAccepted: disclaimerAccepted ?? this.disclaimerAccepted,
    privacyAcknowledged: privacyAcknowledged ?? this.privacyAcknowledged,
  );

  @override
  bool operator ==(Object other) =>
      other is OnboardingRecord &&
      other.disclaimerAccepted == disclaimerAccepted &&
      other.privacyAcknowledged == privacyAcknowledged;

  @override
  int get hashCode => Object.hash(disclaimerAccepted, privacyAcknowledged);
}
