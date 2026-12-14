import 'package:shared_preferences/shared_preferences.dart';

import '../../features/history/history_view_kind.dart';
import '../../features/onboarding/onboarding_record.dart';
import '../../features/onboarding/settings_repository.dart';

/// [SettingsRepository] on the platform's key-value store.
final class SharedPreferencesSettingsRepository implements SettingsRepository {
  SharedPreferencesSettingsRepository(this._prefs);

  static Future<SharedPreferencesSettingsRepository> open() async =>
      SharedPreferencesSettingsRepository(
        await SharedPreferences.getInstance(),
      );

  // The D43(g) disclaimer has its own key (developer's decision, M8), so an
  // install that accepted the old welcome page sees the new safety advice
  // once. Keys from before M8 ('onboarding.disclaimerAccepted',
  // 'onboarding.adultConfirmed') are never read, and delete-all ([clear])
  // removes them.
  static const _disclaimer = 'onboarding.disclaimerAccepted.v2';
  static const _privacy = 'onboarding.privacyAcknowledged';
  static const _introDue = 'onboarding.introDue';
  static const _privacyMode = 'coaching.privacyMode';
  static const _voiceCommands = 'coaching.voiceCommands';
  static const _historyView = 'history.view';

  final SharedPreferences _prefs;

  @override
  Future<OnboardingRecord> loadOnboarding() async => OnboardingRecord(
    disclaimerAccepted: _prefs.getBool(_disclaimer) ?? false,
    privacyAcknowledged: _prefs.getBool(_privacy) ?? false,
    introDue: _prefs.getBool(_introDue) ?? false,
  );

  @override
  Future<void> saveOnboarding(OnboardingRecord record) async {
    await _prefs.setBool(_disclaimer, record.disclaimerAccepted);
    await _prefs.setBool(_privacy, record.privacyAcknowledged);
    await _prefs.setBool(_introDue, record.introDue);
  }

  @override
  Future<bool> loadPrivacyMode() async => _prefs.getBool(_privacyMode) ?? false;

  @override
  Future<void> savePrivacyMode(bool on) async {
    await _prefs.setBool(_privacyMode, on);
  }

  @override
  Future<bool?> loadVoiceCommands() async => _prefs.getBool(_voiceCommands);

  @override
  Future<void> saveVoiceCommands(bool on) async {
    await _prefs.setBool(_voiceCommands, on);
  }

  /// A value this version does not know reads as the Routines view.
  @override
  Future<HistoryView> loadHistoryView() async =>
      HistoryView.values.asNameMap()[_prefs.getString(_historyView)] ??
      HistoryView.routines;

  @override
  Future<void> saveHistoryView(HistoryView view) async {
    await _prefs.setString(_historyView, view.name);
  }

  /// Remove only Formly settings, including pre-M8 keys. Always retry
  /// every key: the plugin evicts cached values even when removal fails.
  @override
  Future<void> clear() async {
    for (final key in const [
      _disclaimer,
      _privacy,
      _introDue,
      _privacyMode,
      _voiceCommands,
      _historyView,
      'onboarding.disclaimerAccepted',
      'onboarding.adultConfirmed',
    ]) {
      if (!await _prefs.remove(key)) {
        throw StateError('Could not remove setting $key');
      }
    }
  }
}
