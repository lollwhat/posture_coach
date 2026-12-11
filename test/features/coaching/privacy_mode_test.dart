import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/coaching/privacy_mode.dart';
import 'package:posture_coach/features/history/history_view.dart';
import 'package:posture_coach/features/onboarding/onboarding_controller.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';

/// Settings whose privacy-mode load waits for [load], and whose save can
/// be made to fail.
class _Settings implements SettingsRepository {
  final _inner = InMemorySettingsRepository();
  final load = Completer<bool>();
  bool failSave = false;
  int saves = 0;

  @override
  Future<bool> loadPrivacyMode() => load.future;

  @override
  Future<void> savePrivacyMode(bool on) async {
    saves++;
    if (failSave) throw Exception('disk full');
    await _inner.savePrivacyMode(on);
  }

  @override
  Future<OnboardingRecord> loadOnboarding() => _inner.loadOnboarding();

  @override
  Future<void> saveOnboarding(OnboardingRecord record) =>
      _inner.saveOnboarding(record);

  @override
  Future<bool?> loadVoiceCommands() => _inner.loadVoiceCommands();

  @override
  Future<void> saveVoiceCommands(bool on) => _inner.saveVoiceCommands(on);

  @override
  Future<HistoryView> loadHistoryView() => _inner.loadHistoryView();

  @override
  Future<void> saveHistoryView(HistoryView view) =>
      _inner.saveHistoryView(view);

  @override
  Future<void> clear() => _inner.clear();
}

void main() {
  group('privacyCoverShown', () {
    test('follows the stored choice', () {
      expect(privacyCoverShown(const AsyncData(true)), isTrue);
      expect(privacyCoverShown(const AsyncData(false)), isFalse);
    });

    test('covers while the choice is loading (safe direction)', () {
      expect(privacyCoverShown(const AsyncLoading()), isTrue);
    });

    test('covers when the choice cannot be read (developer, 6 Dec)', () {
      expect(
        privacyCoverShown(AsyncError(Exception('x'), StackTrace.empty)),
        isTrue,
      );
    });
  });

  late _Settings settings;
  late ProviderContainer container;

  setUp(() {
    settings = _Settings();
    container = ProviderContainer(
      overrides: [settingsRepositoryProvider.overrideWithValue(settings)],
    );
    addTearDown(container.dispose);
  });

  test('a choice that cannot be saved still holds for the session', () async {
    settings
      ..load.complete(false)
      ..failSave = true;
    await container.read(privacyModeProvider.future);
    await container.read(privacyModeProvider.notifier).set(on: true);
    expect(settings.saves, 1);
    expect(container.read(privacyModeProvider).value, isTrue);
  });

  test('a tap while the stored choice loads is not overwritten by the '
      'load', () async {
    container.listen(privacyModeProvider, (_, _) {});
    final tap = container.read(privacyModeProvider.notifier).set(on: true);
    settings.load.complete(false);
    await tap;
    await pumpEventQueue();
    expect(container.read(privacyModeProvider).value, isTrue);
  });
}
