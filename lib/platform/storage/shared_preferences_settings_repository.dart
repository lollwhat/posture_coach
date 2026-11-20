import 'package:shared_preferences/shared_preferences.dart';

import '../../features/onboarding/onboarding_record.dart';
import '../../features/onboarding/settings_repository.dart';

/// [SettingsRepository] on the platform's key-value store.
final class SharedPreferencesSettingsRepository implements SettingsRepository {
  SharedPreferencesSettingsRepository(this._prefs);

  static Future<SharedPreferencesSettingsRepository> open() async =>
      SharedPreferencesSettingsRepository(
        await SharedPreferences.getInstance(),
      );

  static const _disclaimer = 'onboarding.disclaimerAccepted';
  static const _adult = 'onboarding.adultConfirmed';
  static const _privacy = 'onboarding.privacyAcknowledged';

  final SharedPreferences _prefs;

  @override
  Future<OnboardingRecord> loadOnboarding() async => OnboardingRecord(
    disclaimerAccepted: _prefs.getBool(_disclaimer) ?? false,
    adultConfirmed: _prefs.getBool(_adult) ?? false,
    privacyAcknowledged: _prefs.getBool(_privacy) ?? false,
  );

  @override
  Future<void> saveOnboarding(OnboardingRecord record) async {
    await _prefs.setBool(_disclaimer, record.disclaimerAccepted);
    await _prefs.setBool(_adult, record.adultConfirmed);
    await _prefs.setBool(_privacy, record.privacyAcknowledged);
  }

  /// Removes every key the app stored, not only the ones above, so a
  /// setting added later cannot be missed (HE-3).
  @override
  Future<void> clear() async {
    await _prefs.clear();
  }
}
