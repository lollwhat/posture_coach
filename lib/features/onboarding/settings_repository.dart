import 'onboarding_record.dart';

/// Small app settings kept on the device. Providers depend on this
/// interface, never on a concrete store. Session history has its own
/// repository and database (`UserDataStore`, D24); this is not it.
abstract interface class SettingsRepository {
  /// The stored record, or an empty one if nothing is stored.
  Future<OnboardingRecord> loadOnboarding();

  Future<void> saveOnboarding(OnboardingRecord record);

  /// Whether privacy mode is on (D43(h)): the user's last choice, off
  /// until they choose it.
  Future<bool> loadPrivacyMode();

  Future<void> savePrivacyMode(bool on);

  /// Removes every stored setting (HE-3). Loading afterwards gives the
  /// empty record and privacy mode off.
  Future<void> clear();
}

/// Keeps settings for the life of the process only. Used in tests, and as
/// the fallback when the device store cannot be opened: the user is then
/// asked to accept again on the next launch, which is the safe direction.
final class InMemorySettingsRepository implements SettingsRepository {
  InMemorySettingsRepository([this._onboarding = const OnboardingRecord()]);

  OnboardingRecord _onboarding;
  var _privacyMode = false;

  @override
  Future<OnboardingRecord> loadOnboarding() async => _onboarding;

  @override
  Future<void> saveOnboarding(OnboardingRecord record) async {
    _onboarding = record;
  }

  @override
  Future<bool> loadPrivacyMode() async => _privacyMode;

  @override
  Future<void> savePrivacyMode(bool on) async {
    _privacyMode = on;
  }

  @override
  Future<void> clear() async {
    _onboarding = const OnboardingRecord();
    _privacyMode = false;
  }
}
