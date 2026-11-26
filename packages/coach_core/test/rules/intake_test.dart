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

    List<Object?> redFlags(Map<String, Object?> json) =>
        json['redFlagQuestions']! as List<Object?>;

    test('red-flag questions load their level and advice (D27)', () {
      final q = parse((j) {
        (redFlags(j)[2]! as Map)['advice'] = {
          'title': 'Own',
          'body': ['One.', 'Two.'],
        };
      });
      expect(
        [for (final rf in q.redFlagQuestions) rf.level],
        [RedFlagLevel.urgent, RedFlagLevel.checkFirst, RedFlagLevel.outOfScope],
      );
      expect(q.redFlagQuestions[0].advice, isNull);
      expect(q.redFlagQuestions[2].advice!.body, ['One.', 'Two.']);
      expect(q.redFlagAdvice.keys, RedFlagLevel.values);
      expect(q.redFlagAdvice[RedFlagLevel.urgent]!.title, 'Advice urgent');
      expect(q.redFlagQuestion('rf2')!.level, RedFlagLevel.checkFirst);
      expect(q.redFlagQuestion('time'), isNull);
    });

    test('a red-flag question with a missing or unknown level is rejected', () {
      expect(
        () => parse((j) => (redFlags(j)[1]! as Map).remove('level')),
        throwsA(formatError('level')),
      );
      for (final bad in ['emergency', 'Urgent', '', 'check_first']) {
        expect(
          () => parse((j) => (redFlags(j)[1]! as Map)['level'] = bad),
          throwsA(formatError('red-flag level')),
          reason: bad,
        );
      }
    });

    test('a questionnaire with no urgent red-flag question loads, if the rest '
        'is in order (the shipped set has none, by developer choice)', () {
      // Drop the urgent question; the check-first and out-of-scope ones stay
      // in order. The urgent advice stays, since every level needs advice.
      final q = parse((j) => redFlags(j).removeAt(0));
      expect(q.redFlagQuestions.map((rf) => rf.level.name), [
        'checkFirst',
        'outOfScope',
      ]);
      expect(q.redFlagAdvice.keys, containsAll(RedFlagLevel.values));
      // Dropping the urgent one cannot let an out-of-scope question come
      // first: the order rule still holds.
      expect(
        () => parse((j) {
          redFlags(j).removeAt(0);
          redFlags(j).insert(0, redFlags(j).removeAt(1));
        }),
        throwsA(formatError('must come before')),
      );
    });

    test('red-flag questions are ordered most urgent first', () {
      // An urgent question after a check-first one.
      expect(
        () => parse((j) => (redFlags(j)[2]! as Map)['level'] = 'urgent'),
        throwsA(formatError('must come before')),
      );
      expect(
        () => parse((j) => redFlags(j).add(redFlags(j).removeAt(0))),
        throwsA(formatError('must come before')),
      );
      // Several urgent questions first, the rest in any order, is fine.
      final q = parse((j) {
        (redFlags(j)[1]! as Map)['level'] = 'urgent';
        redFlags(j).add(redFlags(j).removeAt(2));
      });
      expect(q.redFlagQuestions.map((rf) => rf.level.name), [
        'urgent',
        'urgent',
        'outOfScope',
      ]);
      // Out of scope before check first would hide a check-first "yes"
      // behind an earlier out-of-scope "yes", since the intake stops there.
      expect(
        () => parse((j) {
          (redFlags(j)[1]! as Map)['level'] = 'outOfScope';
          (redFlags(j)[2]! as Map)['level'] = 'checkFirst';
        }),
        throwsA(formatError('must come before')),
      );
    });

    test('advice is needed for every level, and only known levels', () {
      for (final level in RedFlagLevel.values) {
        expect(
          () => parse((j) => (j['redFlagAdvice']! as Map).remove(level.name)),
          throwsA(formatError('no red-flag advice')),
          reason: level.name,
        );
      }
      expect(
        () => parse(
          (j) => (j['redFlagAdvice']! as Map)['soon'] =
              (j['redFlagAdvice']! as Map)['urgent'],
        ),
        throwsA(formatError('red-flag level')),
      );
      expect(
        () => parse((j) => j.remove('redFlagAdvice')),
        throwsA(formatError('redFlagAdvice')),
      );
    });

    test('advice needs a title and at least one non-empty paragraph', () {
      Map<Object?, Object?> urgent(Map<String, Object?> j) =>
          (j['redFlagAdvice']! as Map)['urgent'] as Map;
      expect(
        () => parse((j) => urgent(j)['title'] = ' '),
        throwsA(formatError('title')),
      );
      expect(
        () => parse((j) => urgent(j)['body'] = <Object?>[]),
        throwsA(formatError('body')),
      );
      expect(
        () => parse((j) => urgent(j)['body'] = ['Fine.', '']),
        throwsA(formatError('body')),
      );
      expect(
        () => parse((j) => urgent(j).remove('status')),
        throwsFormatException,
      );
      expect(
        () => parse(
          (j) => (redFlags(j)[0]! as Map)['advice'] = {'title': 'No body'},
        ),
        throwsFormatException,
      );
      expect(
        () => parse((j) => (redFlags(j)[0]! as Map)['advice'] = 'text'),
        throwsA(formatError('advice')),
      );
    });

    test('placeholder advice marks the whole file', () {
      final q = parse(
        (j) => ((j['redFlagAdvice']! as Map)['checkFirst'] as Map)['status'] =
            'placeholder',
      );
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
