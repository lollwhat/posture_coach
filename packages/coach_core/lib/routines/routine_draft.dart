import 'dose.dart';
import 'routine.dart';

/// A routine being built or edited in the routine builder (R4, RO-2).
/// Unlike [Routine] it may be unfinished: an empty name, no steps yet.
/// [toRoutine] gives the routine to save once [canSave].
///
/// Editing a preset makes a draft of a new routine ([Routine.id] 0) that
/// shows the preset's name: saving it stores the user's own copy, named
/// "`<preset>` (copy)" unless the name was changed (developer's decision, 8
/// Dec), and the preset never changes (RO-3).
final class RoutineDraft {
  RoutineDraft._({
    required this.id,
    required this.name,
    required List<RoutineStep> steps,
    this.presetId,
    this.presetName,
  }) : steps = List.unmodifiable(steps);

  /// A new, empty routine.
  factory RoutineDraft.empty() => RoutineDraft._(id: 0, name: '', steps: []);

  /// A stored routine, to edit.
  factory RoutineDraft.of(Routine routine) {
    if (routine.isPreset) {
      throw ArgumentError.value(routine, 'routine', 'use RoutineDraft.copyOf');
    }
    return RoutineDraft._(
      id: routine.id,
      name: routine.name,
      steps: routine.steps,
    );
  }

  /// Preset [presetId] ([preset]) as a new routine of the user's own,
  /// showing the preset's name until it is changed.
  factory RoutineDraft.copyOf(String presetId, Routine preset) =>
      RoutineDraft._(
        id: 0,
        name: preset.name,
        steps: preset.steps,
        presetId: presetId,
        presetName: preset.name,
      );

  /// "`<name>` (copy)", or "`<name>` (copy 2)", "(copy 3)" and so on when
  /// that name is in [taken] (D62), the name cut so the whole fits
  /// [Routine.maxNameLength] characters. Names in [taken] are compared
  /// trimmed.
  static String copyName(String name, {Iterable<String> taken = const []}) {
    final used = {for (final t in taken) t.trim()};
    for (var n = 1; ; n++) {
      final candidate = _copyName(name, n == 1 ? ' (copy)' : ' (copy $n)');
      if (!used.contains(candidate)) return candidate;
    }
  }

  static String _copyName(String name, String suffix) {
    final room = Routine.maxNameLength - suffix.length;
    final runes = name.trim().runes.toList();
    final kept = runes.length <= room
        ? name.trim()
        : String.fromCharCodes(runes.take(room)).trimRight();
    return '$kept$suffix';
  }

  /// The stored routine's id; 0 for a new routine or a preset's copy.
  final int id;

  /// As typed; trimmed by [toRoutine].
  final String name;

  /// In run order. Unmodifiable.
  final List<RoutineStep> steps;

  /// The preset this draft copies, or null.
  final String? presetId;

  /// The name of the preset this draft copies, or null.
  final String? presetName;

  /// Whether the name, trimmed, is 1 to [Routine.maxNameLength]
  /// characters.
  bool get nameAllowed {
    final length = name.trim().runes.length;
    return length > 0 && length <= Routine.maxNameLength;
  }

  /// Whether another step may be added ([Routine.maxSteps]).
  bool get canAdd => steps.length < Routine.maxSteps;

  /// Whether [toRoutine] gives a routine: a name and at least
  /// [Routine.minSteps] step.
  bool get canSave => nameAllowed && steps.length >= Routine.minSteps;

  RoutineDraft withName(String name) => _with(name: name);

  /// [exerciseId] at [dose] added at the end. Throws [StateError] if
  /// ![canAdd].
  RoutineDraft add(String exerciseId, Dose dose) {
    if (!canAdd) {
      throw StateError('A routine has at most ${Routine.maxSteps} steps');
    }
    return _with(
      steps: [
        ...steps,
        RoutineStep(exerciseId: exerciseId, dose: dose),
      ],
    );
  }

  /// Step [index] removed.
  RoutineDraft remove(int index) {
    RangeError.checkValidIndex(index, steps);
    return _with(steps: [...steps]..removeAt(index));
  }

  /// Step [index] at [dose]. Throws [ArgumentError] if [dose] is a hold for
  /// a reps step, or reps for a hold.
  RoutineDraft withDose(int index, Dose dose) {
    RangeError.checkValidIndex(index, steps);
    final step = steps[index];
    if (dose.isHold != step.dose.isHold) {
      throw ArgumentError.value(dose, 'dose', 'not the kind of step $index');
    }
    return _with(
      steps: [...steps]
        ..[index] = RoutineStep(exerciseId: step.exerciseId, dose: dose),
    );
  }

  /// The step at [from] moved to [to], both indexes into [steps] as it is
  /// now (the step ends up at index [to]).
  RoutineDraft move(int from, int to) {
    RangeError.checkValidIndex(from, steps, 'from');
    RangeError.checkValidIndex(to, steps, 'to');
    final list = [...steps];
    final step = list.removeAt(from);
    list.insert(to, step);
    return _with(steps: list);
  }

  /// The routine to save. A preset's copy still under the preset's name is
  /// named [copyName] of it, distinct from [takenNames] (the user's stored
  /// routines' names, D62). Throws [StateError] unless [canSave].
  Routine toRoutine({Iterable<String> takenNames = const []}) {
    if (!canSave) throw StateError('The draft cannot be saved yet');
    final keptPresetName =
        presetName != null && name.trim() == presetName!.trim();
    return Routine(
      id: id,
      name: keptPresetName ? copyName(name, taken: takenNames) : name,
      steps: steps,
    );
  }

  /// Whether this draft differs from [other] in name (trimmed) or steps.
  bool differsFrom(RoutineDraft other) =>
      name.trim() != other.name.trim() || !_sameSteps(steps, other.steps);

  RoutineDraft _with({String? name, List<RoutineStep>? steps}) =>
      RoutineDraft._(
        id: id,
        name: name ?? this.name,
        steps: steps ?? this.steps,
        presetId: presetId,
        presetName: presetName,
      );

  static bool _sameSteps(List<RoutineStep> a, List<RoutineStep> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
