import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
import 'package:posture_coach/platform/storage/shared_preferences_settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('nothing stored reads as nothing accepted', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = await SharedPreferencesSettingsRepository.open();
    expect(await repo.loadOnboarding(), const OnboardingRecord());
  });

  test('a saved record is read back by a new repository', () async {
    SharedPreferences.setMockInitialValues({});
    const record = OnboardingRecord(
      disclaimerAccepted: true,
      adultConfirmed: true,
    );
    await (await SharedPreferencesSettingsRepository.open()).saveOnboarding(
      record,
    );
    final reopened = await SharedPreferencesSettingsRepository.open();
    expect(await reopened.loadOnboarding(), record);
    // D28: the camera-privacy note is no longer part of onboarding.
    expect((await reopened.loadOnboarding()).isComplete, isTrue);
  });

  test('the camera-privacy note, seen later, is stored too (ON-3)', () async {
    SharedPreferences.setMockInitialValues({});
    const record = OnboardingRecord(
      disclaimerAccepted: true,
      adultConfirmed: true,
      privacyAcknowledged: true,
    );
    await (await SharedPreferencesSettingsRepository.open()).saveOnboarding(
      record,
    );
    final reopened = await SharedPreferencesSettingsRepository.open();
    expect(await reopened.loadOnboarding(), record);
  });
}
