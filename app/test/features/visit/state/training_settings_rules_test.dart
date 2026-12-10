import 'package:chagocnote/features/visit/api/training_models.dart';
import 'package:chagocnote/features/visit/state/training_settings_rules.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/visit_fixtures.dart';

typedef _Row = ({String name, int position});

int _pos(_Row r) => r.position;

_Row _row(String name, int position) => (name: name, position: position);

void main() {
  sampleTests();
  group('cleanSettingLabel', () {
    test('앞뒤 공백을 걷고, 비면 null', () {
      expect(cleanSettingLabel('  목표  '), '목표');
      expect(cleanSettingLabel('   '), isNull);
    });
  });

  group('settingLabelProblem', () {
    test('빈 이름·31자·줄바꿈은 각 문구, 30자는 통과', () {
      expect(settingLabelProblem(''), AppStrings.settingNameEmpty);
      expect(settingLabelProblem('   '), AppStrings.settingNameEmpty);
      expect(settingLabelProblem('a' * 31), AppStrings.settingNameTooLong);
      expect(settingLabelProblem('한\n줄'), AppStrings.settingNameOneLine);
      expect(settingLabelProblem('가' * 30), isNull);
    });

    test('ZWJ 로 이은 이모지 이름은 통과하고, 줄 구분은 막는다', () {
      expect(settingLabelProblem('👩\u200d👧 산책'), isNull);
      expect(settingLabelProblem('한\u2028줄'), AppStrings.settingNameOneLine);
    });

    test('글자 수는 코드 포인트로 센다', () {
      expect(settingLabelProblem('🐶' * 30), isNull);
      expect(settingLabelProblem('🐶' * 31), AppStrings.settingNameTooLong);
    });
  });

  group('fieldUnitProblem', () {
    test('10자를 넘으면 문구, 아니면 null', () {
      expect(fieldUnitProblem('가' * 11), AppStrings.fieldUnitTooLong);
      expect(fieldUnitProblem('가' * 10), isNull);
      expect(fieldUnitProblem(''), isNull);
    });
  });

  group('renumbered', () {
    final a = _row('a', 0), b = _row('b', 1), c = _row('c', 2);

    test('맨 끝을 올리면 이웃과 맞바꾸고 바뀌는 것만 싣는다', () {
      expect(renumbered([a, b, c], 2, up: true, positionOf: _pos), [
        (c, 1),
        (b, 2),
      ]);
    });

    test('같은 위치가 있어도 새 차례를 0 부터 매긴다', () {
      final a0 = _row('a', 0), b0 = _row('b', 0), c1 = _row('c', 1);

      // 새 차례 b,a,c → 0,1,2. b 는 0 그대로라 빠진다.
      expect(renumbered([a0, b0, c1], 1, up: true, positionOf: _pos), [
        (a0, 1),
        (c1, 2),
      ]);
    });

    test('아래로 옮긴다', () {
      expect(renumbered([a, b, c], 0, up: false, positionOf: _pos), [
        (b, 0),
        (a, 1),
      ]);
    });

    test('맨 위의 위·맨 아래의 아래·범위 밖은 빈 목록', () {
      expect(renumbered([a, b, c], 0, up: true, positionOf: _pos), isEmpty);
      expect(renumbered([a, b, c], 2, up: false, positionOf: _pos), isEmpty);
      expect(renumbered([a, b, c], 5, up: true, positionOf: _pos), isEmpty);
      expect(renumbered([a, b, c], -1, up: false, positionOf: _pos), isEmpty);
    });
  });
}

TrainingForm _form({
  Map<String, Map<String, dynamic>> change = const {},
  List<Map<String, dynamic>>? activities,
  List<Map<String, dynamic>>? situations,
  List<Map<String, dynamic>> groomingFields = const [],
  List<Map<String, dynamic>> trainingFields = const [],
}) {
  final base = trainingFormJson();
  final fields = [
    for (final f in (base['fields'] as List).cast<Map<String, dynamic>>())
      {...f, 'report_visible': true, ...?change[f['code']]},
  ];
  return TrainingForm.fromJson(
    trainingFormJson(
      fields: fields,
      activities: activities,
      situations: situations,
      groomingFields: groomingFields,
      trainingFields: trainingFields,
    ),
  );
}

void sampleTests() {
  group('sampleTrainingOf', () {
    test('켠 줄이 웹 순서의 본보기 글로 채워진다', () {
      final s = sampleTrainingOf(_form());
      final t = s.training!;
      expect(t.program, AppStrings.reportTrainingSampleProgram);
      expect(t.goal!.label, '오늘의 목표');
      expect(t.goal!.text, AppStrings.reportTrainingSampleGoal);
      expect(t.activities!.items, ['매트', '욕조']);
      expect(t.tension!.level, 2);
      expect(t.tension!.name, '긴장');
      expect(t.reactions!.items.map((r) => (r.label, r.level, r.name)), [
        ('목욕', 3, '불안'),
        ('드라이', 1, '약간 긴장'),
      ]);
      expect(t.stopped!.text, AppStrings.reportTrainingSampleStopped);
      expect(t.homework!.text, AppStrings.reportTrainingSampleHomework);
      expect(s.extras, isEmpty);
    });

    test('알림장에 켜지 않은 칸·끈 칸·reportable 이 아닌 칸은 없다', () {
      final s = sampleTrainingOf(
        _form(
          change: {
            'goal': {'report_visible': false},
            'tension': {'hidden': true},
            'note': {'report_visible': true},
            'next_plan': {'report_visible': true},
          },
        ),
      );
      final t = s.training!;
      expect(t.goal, isNull);
      expect(t.tension, isNull);
      expect(t.program, isNotNull);
    });

    test('끈 한 것·상황은 건너뛰고, 없으면 줄이 없다', () {
      final form = _form(
        activities: [
          {'id': 1, 'code': null, 'label': 'a', 'position': 1, 'hidden': true},
          {'id': 2, 'code': null, 'label': 'b', 'position': 2, 'hidden': false},
        ],
        situations: [
          {'id': 11, 'code': null, 'label': 'x', 'position': 1, 'hidden': true},
        ],
      );
      final t = sampleTrainingOf(form).training!;
      expect(t.activities!.items, ['b']);
      expect(t.reactions, isNull);
      final none = sampleTrainingOf(_form(activities: []));
      expect(none.training!.activities, isNull);
    });

    test('켠 매장 칸만 종류별 본보기 값과 단위로 나온다', () {
      final s = sampleTrainingOf(
        _form(
          groomingFields: [
            recordFieldJson(id: 1, label: '길이', unit: 'mm', reportVisible: true),
            recordFieldJson(id: 2, label: '안 보임'),
          ],
          trainingFields: [
            recordFieldJson(id: 3, label: '글', kind: 'text', reportVisible: true),
            recordFieldJson(id: 4, label: '검', kind: 'check', reportVisible: true),
          ],
        ),
      );
      expect(s.extras.map((e) => (e.label, e.value)), [('길이', '3mm')]);
      expect(s.training!.extras.map((e) => (e.label, e.value)), [
        ('글', AppStrings.reportTrainingSampleText),
        ('검', AppStrings.reportTrainingSampleCheck),
      ]);
    });

    test('나갈 줄이 하나도 없으면 training 이 null', () {
      final s = sampleTrainingOf(
        _form(
          change: {
            for (final c in [
              'program', 'goal', 'activities', 'tension', 'reactions',
              'stopped', 'homework',
            ])
              c: {'report_visible': false},
          },
        ),
      );
      expect(s.training, isNull);
      expect(s.extras, isEmpty);
    });
  });
}
