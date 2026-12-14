import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/history/history_view.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';
import 'package:posture_coach/platform/storage/shared_preferences_settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Delete all after startup (HE-3)', () {
    for (final failOpen in [true, false]) {
      test('recovers from a failed ${failOpen ? "open" : "read"}', () async {
        SharedPreferences.setMockInitialValues({
          'onboarding.disclaimerAccepted.v2': failOpen ? true : 'invalid',
          'onboarding.disclaimerAccepted': true,
          'onboarding.adultConfirmed': true,
          'onboarding.privacyAcknowledged': true,
          'onboarding.introDue': true,
          'coaching.privacyMode': true,
          'coaching.voiceCommands': true,
          'history.view': 'exercises',
          'unrelated': 'keep',
        });
        var first = true;
        final (settings, initial) = await loadInitialSettings(() async {
          if (failOpen && first) {
            first = false;
            throw StateError('offline');
          }
          return SharedPreferencesSettingsRepository.open();
        });
        expect(initial, const OnboardingRecord());
        expect(await settings.loadVoiceCommands(), isNull);
        await settings.saveVoiceCommands(false);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool('coaching.voiceCommands'), isTrue);

        await deleteAllUserData(InMemoryUserDataStore(), settings);
        expect(await settings.loadVoiceCommands(), isNull);
        await prefs.reload();
        final reopened = await SharedPreferencesSettingsRepository.open();
        expect(await reopened.loadVoiceCommands(), isNull);
        expect(await reopened.loadOnboarding(), const OnboardingRecord());
        expect(prefs.getKeys(), {'unrelated'});
        expect(prefs.getString('unrelated'), 'keep');
      });
    }

    test(
      'failed reopen reports failure and leaves temporary choices intact',
      () async {
        final (settings, _) = await loadInitialSettings(
          () async => throw StateError('offline'),
        );
        await settings.saveVoiceCommands(false);
        await expectLater(
          deleteAllUserData(InMemoryUserDataStore(), settings),
          throwsStateError,
        );
        expect(await settings.loadVoiceCommands(), isFalse);
      },
    );

    for (final throws in [false, true]) {
      test(
        'removal ${throws ? "exception" : "returning false"} fails deletion',
        () async {
          final prefs = _FailingPreferences(throws);
          final repo = SharedPreferencesSettingsRepository(prefs);
          await expectLater(
            deleteAllUserData(InMemoryUserDataStore(), repo),
            throwsStateError,
          );
          prefs.fail = false;
          await deleteAllUserData(InMemoryUserDataStore(), repo);
          expect(prefs.voiceAttempts, 2);
        },
      );
    }
  });

  test('nothing stored reads as nothing accepted', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = await SharedPreferencesSettingsRepository.open();
    expect(await repo.loadOnboarding(), const OnboardingRecord());
  });

  test('a saved record is read back by a new repository', () async {
    SharedPreferences.setMockInitialValues({});
    const record = OnboardingRecord(disclaimerAccepted: true);
    await (await SharedPreferencesSettingsRepository.open()).saveOnboarding(
      record,
    );
    final reopened = await SharedPreferencesSettingsRepository.open();
    expect(await reopened.loadOnboarding(), record);
    // D28: the camera-privacy note is no longer part of onboarding.
    expect((await reopened.loadOnboarding()).isComplete, isTrue);
  });

  test('a due first-run intro is stored, and finishing it is too '
      '(D62)', () async {
    SharedPreferences.setMockInitialValues({});
    const due = OnboardingRecord(disclaimerAccepted: true, introDue: true);
    await (await SharedPreferencesSettingsRepository.open()).saveOnboarding(
      due,
    );
    var reopened = await SharedPreferencesSettingsRepository.open();
    expect(await reopened.loadOnboarding(), due);
    await reopened.saveOnboarding(due.copyWith(introDue: false));
    reopened = await SharedPreferencesSettingsRepository.open();
    expect(
      await reopened.loadOnboarding(),
      const OnboardingRecord(disclaimerAccepted: true),
    );
    await reopened.clear();
    expect(await reopened.loadOnboarding(), const OnboardingRecord());
  });

  test('the camera-privacy note, seen later, is stored too (ON-3)', () async {
    SharedPreferences.setMockInitialValues({});
    const record = OnboardingRecord(
      disclaimerAccepted: true,
      privacyAcknowledged: true,
    );
    await (await SharedPreferencesSettingsRepository.open()).saveOnboarding(
      record,
    );
    final reopened = await SharedPreferencesSettingsRepository.open();
    expect(await reopened.loadOnboarding(), record);
  });

  test('an acceptance of the old welcome page does not count: the D43(g) '
      'disclaimer is shown once (ON-1)', () async {
    SharedPreferences.setMockInitialValues({
      'onboarding.disclaimerAccepted': true,
      'onboarding.adultConfirmed': true,
      'onboarding.privacyAcknowledged': true,
    });
    final repo = await SharedPreferencesSettingsRepository.open();
    final record = await repo.loadOnboarding();
    expect(record.disclaimerAccepted, isFalse);
    expect(record.isComplete, isFalse);
    // The camera note was about the same camera use; it stays seen.
    expect(record.privacyAcknowledged, isTrue);
  });

  group('History view (R5)', () {
    test('Routines until chosen; a choice is read back by a new '
        'repository', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = await SharedPreferencesSettingsRepository.open();
      expect(await repo.loadHistoryView(), HistoryView.routines);
      await repo.saveHistoryView(HistoryView.exercises);
      final reopened = await SharedPreferencesSettingsRepository.open();
      expect(await reopened.loadHistoryView(), HistoryView.exercises);
    });

    test('an unknown stored value reads as Routines', () async {
      SharedPreferences.setMockInitialValues({'history.view': 'calendar'});
      final repo = await SharedPreferencesSettingsRepository.open();
      expect(await repo.loadHistoryView(), HistoryView.routines);
    });

    test('delete-all resets it to Routines (HE-3)', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = await SharedPreferencesSettingsRepository.open();
      await repo.saveHistoryView(HistoryView.exercises);
      await repo.clear();
      expect(await repo.loadHistoryView(), HistoryView.routines);
    });
  });
}

class _FailingPreferences extends Fake implements SharedPreferences {
  _FailingPreferences(this.throwOnFailure);
  final bool throwOnFailure;
  bool fail = true;
  int voiceAttempts = 0;

  @override
  Future<bool> remove(String key) async {
    if (key != 'coaching.voiceCommands') return true;
    voiceAttempts++;
    if (fail && throwOnFailure) throw StateError('write failed');
    return !fail;
  }
}
