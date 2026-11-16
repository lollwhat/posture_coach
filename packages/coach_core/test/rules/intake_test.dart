import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import '../fixtures/format_error.dart';
import 'rules_support.dart';

void main() {
  group('IntakeResponse regions (IQ-1)', () {
    IntakeResponse withRegions(Set<String> regions) =>
        IntakeResponse(answeredAt: answeredAt, regions: regions);

    test('one or two regions are accepted', () {
      expect(withRegions({'shoulders'}).regions, {'shoulders'});
      expect(withRegions({'shoulders', 'hips'}).regions, hasLength(2));
    });

    test('no region is rejected', () {
      expect(() => withRegions({}), throwsArgumentError);
    });

    test('three or more regions are rejected', () {
      expect(() => withRegions({'a', 'b', 'c'}), throwsArgumentError);
      expect(() => withRegions({'a', 'b', 'c', 'd'}), throwsArgumentError);
    });

    test('is immutable', () {
      final response = withRegions({'hips'});
      expect(() => response.regions.add('shoulders'), throwsUnsupportedError);
      expect(() => response.answers['x'] = 'y', throwsUnsupportedError);
      expect(
        () => response.redFlagAnswers['x'] = false,
        throwsUnsupportedError,
      );
    });
  });

  group('IntakeQuestionnaire', () {
    IntakeQuestionnaire parse(void Function(Map<String, Object?> json) edit) {
      final json = demoQuestionnaireJson();
      edit(json);
      return IntakeQuestionnaire.fromJson(copyJson(json));
    }

    List<Object?> questions(Map<String, Object?> json) =>
        json['questions']! as List<Object?>;

    test('loads regions, red-flag questions and questions in order', () {
      final q = parse((_) {});
      expect(q.version, 't1');
      expect(q.regions.map((r) => r.id), ['a', 'b']);
      expect(q.redFlagQuestions.map((r) => r.id), ['rf1', 'rf2', 'rf3']);
      expect(q.sessionTimeQuestion.id, 'time');
      expect(q.isPlaceholder, isFalse);
    });

    test('emphasis questions are asked only for selected regions', () {
      final q = parse((_) {});
      expect(q.questionsFor({'a'}).map((x) => x.id), [
        'time',
        'extra',
        'boost',
      ]);
      expect(q.questionsFor({'b'}).map((x) => x.id), ['time', 'extra']);
    });

    test('a questionnaire with no red-flag question is rejected (NF-7)', () {
      expect(
        () => parse((j) => j['redFlagQuestions'] = <Object?>[]),
        throwsA(formatError('red-flag')),
      );
      expect(
        () => parse((j) => j.remove('redFlagQuestions')),
        throwsFormatException,
      );
    });

    test('a placeholder question marks the whole file', () {
      final withQuestion = parse(
        (j) => (questions(j)[1]! as Map)['status'] = 'placeholder',
      );
      expect(withQuestion.isPlaceholder, isTrue);
    });

    test('a placeholder red-flag question marks the whole file', () {
      final q = parse((j) {
        final first = (j['redFlagQuestions']! as List).first as Map;
        first['status'] = 'placeholder';
      });
      expect(q.status, ContentStatus.reviewed);
      expect(q.isPlaceholder, isTrue);
    });

    test('needs exactly one session time question', () {
      expect(
        () => parse((j) => questions(j).removeAt(0)),
        throwsA(formatError('sessionTime')),
      );
      expect(
        () => parse(
          (j) => questions(j).add({...questions(j)[0]! as Map, 'id': 'time2'}),
        ),
        throwsA(formatError('sessionTime')),
      );
    });

    test('session time options need minutes; other options must not', () {
      expect(
        () => parse((j) {
          final time = questions(j)[0]! as Map;
          ((time['options'] as List).first as Map).remove('minutes');
        }),
        throwsA(formatError('minutes')),
      );
      expect(
        () => parse((j) {
          final extra = questions(j)[1]! as Map;
          extra['options'] = [
            {'id': 'yes', 'label': 'Yes', 'minutes': 5},
            {'id': 'no', 'label': 'No'},
          ];
        }),
        throwsA(formatError('minutes')),
      );
    });

    test('repeated ids are rejected, across red-flag and other questions', () {
      expect(
        () => parse((j) => (questions(j)[1]! as Map)['id'] = 'rf1'),
        throwsA(formatError('repeats')),
      );
      expect(
        () => parse(
          (j) => (j['regions']! as List).add({'id': 'a', 'label': 'Again'}),
        ),
        throwsA(formatError('repeats')),
      );
    });

    test('an emphasis question needs a known region', () {
      expect(
        () => parse((j) => (questions(j)[2]! as Map)['region'] = 'knees'),
        throwsA(formatError('unknown region')),
      );
      expect(
        () => parse((j) => (questions(j)[2]! as Map).remove('region')),
        throwsA(formatError('names a region')),
      );
    });

    test('blank text and unknown status are rejected', () {
      expect(
        () => parse((j) => (questions(j)[1]! as Map)['text'] = ' '),
        throwsFormatException,
      );
      expect(() => parse((j) => j['status'] = 'final'), throwsFormatException);
      expect(() => IntakeQuestionnaire.parse('[]'), throwsFormatException);
    });
  });
}
