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
    expect((await reopened.loadOnboarding()).isComplete, isFalse);
  });
}
