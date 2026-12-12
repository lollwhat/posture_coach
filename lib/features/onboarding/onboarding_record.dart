/// What the user has agreed to during onboarding. Stored on the device so it
/// survives a restart (ON-1).
final class OnboardingRecord {
  const OnboardingRecord({
    this.disclaimerAccepted = false,
    this.privacyAcknowledged = false,
    this.introDue = false,
  });

  /// Accepted the disclaimer: the app does not diagnose or treat, and its
  /// safety advice (ON-1, D43(g)).
  final bool disclaimerAccepted;

  /// Has seen the camera-privacy explanation (ON-3). Not part of
  /// onboarding since D28: it is shown just before the first camera
  /// permission request, when the user first starts an exercise.
  final bool privacyAcknowledged;

  /// The first-run intro (D62) is still to be shown: set when the
  /// disclaimer is accepted, cleared when the intro is finished or skipped.
  /// Stored as "due" rather than "seen", so an install that accepted the
  /// disclaimer before the intro existed does not see it, and a cleared
  /// record (after "Delete all my data") shows it again after the
  /// disclaimer.
  final bool introDue;

  /// Onboarding is done: the disclaimer accepted (ON-1). There is no age
  /// check since D43(d).
  bool get isComplete => disclaimerAccepted;

  OnboardingRecord copyWith({
    bool? disclaimerAccepted,
    bool? privacyAcknowledged,
    bool? introDue,
  }) => OnboardingRecord(
    disclaimerAccepted: disclaimerAccepted ?? this.disclaimerAccepted,
    privacyAcknowledged: privacyAcknowledged ?? this.privacyAcknowledged,
    introDue: introDue ?? this.introDue,
  );

  @override
  bool operator ==(Object other) =>
      other is OnboardingRecord &&
      other.disclaimerAccepted == disclaimerAccepted &&
      other.privacyAcknowledged == privacyAcknowledged &&
      other.introDue == introDue;

  @override
  int get hashCode =>
      Object.hash(disclaimerAccepted, privacyAcknowledged, introDue);
}
