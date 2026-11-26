import 'package:coach_core/coach_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../history/history_providers.dart';
import 'programme_content.dart';

/// The pages of the intake, in order. Red-flag questions come before every
/// other question (IQ-2), one at a time in data order, urgent first (D27).
enum IntakeStep { regions, redFlags, questions }

/// The intake so far, and its outcome once the rule engine has given one.
final class IntakeState {
  IntakeState({
    this.step = IntakeStep.regions,
    Set<String> regions = const {},
    Map<String, bool> redFlagAnswers = const {},
    Map<String, String> answers = const {},
    this.result,
    this.programmeId,
  }) : regions = Set.unmodifiable(regions),
       redFlagAnswers = Map.unmodifiable(redFlagAnswers),
       answers = Map.unmodifiable(answers);

  final IntakeStep step;
  final Set<String> regions;

  /// By red-flag question id; true is "yes".
  final Map<String, bool> redFlagAnswers;

  /// Chosen option id by question id.
  final Map<String, String> answers;

  /// What the rule engine returned: null while the intake is unfinished,
  /// otherwise a [ProfessionalAdvice] or a [ProgrammeGenerated]. Only the
  /// engine can create either.
  final ProgrammeResult? result;

  /// The stored id of [programme], which sessions refer to. Null without a
  /// programme.
  final String? programmeId;

  /// A red-flag question was answered "yes". The intake is over for this
  /// run of the app and no programme can follow (NF-7).
  bool get advisedToSeeProfessional => result is ProfessionalAdvice;

  /// The programme, if the engine generated one.
  Programme? get programme => switch (result) {
    ProgrammeGenerated(:final programme) => programme,
    _ => null,
  };

  bool get canLeaveRegions =>
      regions.isNotEmpty && regions.length <= IntakeResponse.maxRegions;

  IntakeState _with({
    IntakeStep? step,
    Set<String>? regions,
    Map<String, bool>? redFlagAnswers,
    Map<String, String>? answers,
    ProgrammeResult? result,
    String? programmeId,
  }) => IntakeState(
    step: step ?? this.step,
    regions: regions ?? this.regions,
    redFlagAnswers: redFlagAnswers ?? this.redFlagAnswers,
    answers: answers ?? this.answers,
    result: result ?? this.result,
    programmeId: programmeId ?? this.programmeId,
  );
}

/// Collects the intake answers and asks the rule engine for the outcome.
///
/// It holds no rules of its own: whether a programme or professional advice
/// follows is decided by [ProgrammeRuleEngine.generate] alone. Once the
/// engine has given a result the state never changes again, so a red-flag
/// "yes" cannot be taken back in this run of the app (NF-7).
///
/// A generated programme is stored with its intake (HE-1). At start-up the
/// stored intake goes through the rule engine again, so a reopened app
/// shows a programme only if the current content and red-flag gate still
/// give one (NF-7, D19); there is no other way to get a programme. A
/// red-flag result is never stored.
final class IntakeController extends Notifier<IntakeState> {
  @override
  IntakeState build() {
    // Rebuilt at most once: when the content becomes ready. The intake
    // screen shows a spinner until then, so no answers are lost, and a
    // later change to the gate can never replace a result (NF-7).
    ref.watch(contentGateProvider.select((g) => g.value is ContentReady));
    final gate = ref.read(contentGateProvider).value;
    final stored = ref.read(storedAtStartProvider).programme;
    _saving = Future.value();
    if (stored == null || gate is! ContentReady) return IntakeState();
    return _restore(gate.engine, stored);
  }

  /// Completes when the last programme save has finished, failed or not.
  /// Sessions refer to the programme, so they wait for it.
  Future<void> get saving => _saving;
  Future<void> _saving = Future.value();

  IntakeState _restore(ProgrammeRuleEngine engine, SavedProgramme stored) {
    final intake = stored.intake;
    final ProgrammeResult result;
    try {
      result = engine.generate(intake);
    } on ArgumentError catch (e) {
      // A RangeError is a bug, not stale data.
      if (e is RangeError) rethrow;
      // The stored intake answers a question the current content no longer
      // has (e.g. daily sitting time, removed in D28): ask again.
      return IntakeState();
    }
    final restored = IntakeState(
      step: IntakeStep.questions,
      regions: intake.regions,
      redFlagAnswers: intake.redFlagAnswers,
      answers: intake.answers,
    );
    switch (result) {
      case ProgrammeGenerated(:final programme):
        // The same intake under a changed rule table gives a different
        // programme: store it as a new one with its own version (RE-5).
        final id = programme == stored.programme
            ? stored.id
            : _save(intake, programme);
        return restored._with(result: result, programmeId: id);
      case ProfessionalAdvice():
        return restored._with(result: result);
      case IntakeIncomplete():
        // The questions changed since; the intake is asked again.
        return IntakeState();
    }
  }

  /// Stores [programme] with [intake] and returns its new id. A failure
  /// leaves the programme in memory for this run only.
  String _save(IntakeResponse intake, Programme programme) {
    final now = ref.read(clockProvider)();
    final saved = SavedProgramme(
      id: 'p${now.microsecondsSinceEpoch}',
      createdAt: now,
      intake: intake,
      programme: programme,
    );
    final repository = ref.read(programmeRepositoryProvider);
    _saving = _saving.then((_) async {
      try {
        await repository.saveProgramme(saved);
      } on Exception {
        // Not stored: the app asks for the intake again next launch.
      } on ArgumentError {
        // Not stored: the app asks for the intake again next launch.
      }
    });
    return saved.id;
  }

  /// Throws [StateError] unless the content gate lets intake run (D19).
  ProgrammeRuleEngine get _engine =>
      switch (ref.read(contentGateProvider).value) {
        ContentReady(:final engine) => engine,
        _ => throw StateError('Intake content is not available'),
      };

  bool get _finished => state.result != null;

  /// Selects or clears a region. A third region is not accepted (IQ-1).
  void toggleRegion(String regionId) {
    if (_finished) return;
    final regions = {...state.regions};
    if (!regions.remove(regionId)) {
      if (regions.length >= IntakeResponse.maxRegions) return;
      regions.add(regionId);
    }
    final asked = {
      for (final q in _engine.questionnaire.questionsFor(regions)) q.id,
    };
    state = state._with(
      regions: regions,
      // Drop answers to questions that are no longer asked.
      answers: {
        for (final MapEntry(:key, :value) in state.answers.entries)
          if (asked.contains(key)) key: value,
      },
    );
  }

  void submitRegions() {
    if (_finished || !state.canLeaveRegions) return;
    state = state._with(step: IntakeStep.redFlags);
  }

  /// The red-flag question to ask now: the first one, in data order, with
  /// no answer. Null once every one is answered.
  RedFlagQuestion? get currentRedFlag {
    for (final q in _engine.questionnaire.redFlagQuestions) {
      if (!state.redFlagAnswers.containsKey(q.id)) return q;
    }
    return null;
  }

  /// Answers the current red-flag question; any other is ignored, so the
  /// questions are always answered in data order, urgent first (D27).
  ///
  /// A "yes" ends the red-flag step at once: the rule engine gives the
  /// advice for its level without the rest being asked. A "no" to the last
  /// question moves on to the other questions without asking the engine.
  void answerRedFlag(String questionId, {required bool yes}) {
    if (_finished || state.step != IntakeStep.redFlags) return;
    if (currentRedFlag?.id != questionId) return;
    state = state._with(
      redFlagAnswers: {...state.redFlagAnswers, questionId: yes},
    );
    if (yes) {
      submit();
    } else if (currentRedFlag == null) {
      // Every answer is "no": continue to the other questions, which end
      // with "View my programme" (D27), even if they are already answered.
      state = state._with(step: IntakeStep.questions);
    }
  }

  void answer(String questionId, String optionId) {
    if (_finished) return;
    state = state._with(answers: {...state.answers, questionId: optionId});
  }

  /// One page back; nothing once there is a result. Within the red-flag
  /// step, back asks the previous red-flag question again.
  void back() {
    if (_finished || state.step == IntakeStep.regions) return;
    final answered = [
      for (final q in _engine.questionnaire.redFlagQuestions)
        if (state.redFlagAnswers.containsKey(q.id)) q.id,
    ];
    if (answered.isEmpty) {
      state = state._with(step: IntakeStep.regions);
      return;
    }
    // Only "no" answers can be here: a "yes" has already ended the intake.
    state = IntakeState(
      step: IntakeStep.redFlags,
      regions: state.regions,
      redFlagAnswers: {...state.redFlagAnswers}..remove(answered.last),
      answers: state.answers,
    );
  }

  /// Hands the answers so far to the rule engine. Called at the end of the
  /// red-flag page and at the end of the questions page.
  void submit() {
    if (_finished || !state.canLeaveRegions) return;
    final engine = _engine;
    final response = IntakeResponse(
      answeredAt: ref.read(clockProvider)(),
      regions: state.regions,
      redFlagAnswers: state.redFlagAnswers,
      answers: state.answers,
    );
    final result = engine.generate(response);
    switch (result) {
      case ProfessionalAdvice():
        // Not stored (PR #7): advice lasts for this run of the app only.
        state = state._with(result: result);
      case ProgrammeGenerated(:final programme):
        state = state._with(
          result: result,
          programmeId: _save(response, programme),
        );
      case IntakeIncomplete(:final unansweredQuestionIds):
        final redFlagIds = {
          for (final q in engine.questionnaire.redFlagQuestions) q.id,
        };
        // The other questions are only shown once every red-flag question
        // has an answer and none is "yes".
        if (!unansweredQuestionIds.any(redFlagIds.contains)) {
          state = state._with(step: IntakeStep.questions);
        }
    }
  }
}

final intakeControllerProvider =
    NotifierProvider<IntakeController, IntakeState>(IntakeController.new);
