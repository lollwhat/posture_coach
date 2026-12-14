import '../history/history_view_kind.dart';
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

  /// Whether voice commands are on (D58): the user's answer, or `null`
  /// until they are asked.
  Future<bool?> loadVoiceCommands();

  Future<void> saveVoiceCommands(bool on);

  /// Which History view shows (R5): the user's last choice, Routines until
  /// they choose. A display setting only.
  Future<HistoryView> loadHistoryView();

  Future<void> saveHistoryView(HistoryView view);

  /// Removes every stored setting (HE-3). Loading afterwards gives the
  /// empty record, privacy mode off, voice commands not asked and the
  /// Routines view.
  Future<void> clear();
}

/// Read consent before routing. A failed open or a malformed value must
/// never unlock onboarding or prevent a later delete-all (ON-1, HE-3).
Future<(SettingsRepository, OnboardingRecord)> loadInitialSettings(
  Future<SettingsRepository> Function() open,
) async {
  try {
    final settings = await open();
    return (settings, await settings.loadOnboarding());
  } catch (_) {
    // Retry only for deletion, without reading the malformed values.
    final fallback = InMemorySettingsRepository._fallback(open);
    return (fallback, const OnboardingRecord());
  }
}

/// Keeps settings for the life of the process only. Used in tests, and as
/// the fallback when the device store cannot be opened: the user is then
/// asked to accept again on the next launch, which is the safe direction.
final class InMemorySettingsRepository implements SettingsRepository {
  InMemorySettingsRepository([this._onboarding = const OnboardingRecord()])
    : _openForDeletion = null;

  InMemorySettingsRepository._fallback(this._openForDeletion)
    : _onboarding = const OnboardingRecord();

  final Future<SettingsRepository> Function()? _openForDeletion;

  OnboardingRecord _onboarding;
  var _privacyMode = false;
  bool? _voiceCommands;
  var _historyView = HistoryView.routines;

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
  Future<bool?> loadVoiceCommands() async => _voiceCommands;

  @override
  Future<void> saveVoiceCommands(bool on) async {
    _voiceCommands = on;
  }

  @override
  Future<HistoryView> loadHistoryView() async => _historyView;

  @override
  Future<void> saveHistoryView(HistoryView view) async {
    _historyView = view;
  }

  @override
  Future<void> clear() async {
    final open = _openForDeletion;
    if (open != null) {
      final persistent = await open();
      await persistent.clear();
    }
    _onboarding = const OnboardingRecord();
    _privacyMode = false;
    _voiceCommands = null;
    _historyView = HistoryView.routines;
  }
}
