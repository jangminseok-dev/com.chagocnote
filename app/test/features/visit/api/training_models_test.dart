import 'package:chagocnote/features/visit/api/record_models.dart';
import 'package:chagocnote/features/visit/api/training_models.dart';
import 'package:chagocnote/features/visit/api/visit_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/visit_fixtures.dart';

RecordInput _input({TrainingPatch? training, List<FieldValueInput>? fieldValues}) =>
    RecordInput(
      version: 2,
      weightKg: 4.2,
      careNote: null,
      internalNote: null,
      paymentMethod: null,
      totalAmount: null,
      items: const [],
      media: const [],
      training: training,
      fieldValues: fieldValues,
    );

void main() {
  test('양식을 읽는다 — 단계·칸 설정·두 목록·두 부분의 매장 칸', () {
    final form = TrainingForm.fromJson(trainingFormJson());

    expect(form.levels.length, 6);
    expect(form.levelName(4), '심함');
    expect(form.levelName(9), isNull);
    expect(form.labelOf('goal', 'x'), '오늘의 목표');
    expect(form.labelOf('없는 칸', 'x'), 'x');
    expect(form.isHidden('note'), false);
    expect(form.activities.first.label, '매트');
    expect(form.situations.map((o) => o.id), [11, 12, 13]);
    expect(form.groomingFields.isEmpty, true);
    expect(form.trainingFields.isEmpty, true);

    final withFields = TrainingForm.fromJson(
      trainingFormJson(
        groomingFields: [recordFieldJson(id: 7, unit: 'mm')],
        trainingFields: [recordFieldJson(id: 8, kind: 'check')],
      ),
    );
    expect(withFields.groomingFields.single.unit, 'mm');
    expect(withFields.trainingFields.single.kind, FieldKind.check);
  });

  test('모르는 종류의 매장 칸은 버리고 나머지는 읽는다', () {
    final form = TrainingForm.fromJson(
      trainingFormJson(
        groomingFields: [
          recordFieldJson(id: 7, kind: 'choice'),
          recordFieldJson(id: 8, kind: 'text'),
        ],
      ),
    );

    expect(form.groomingFields.map((f) => f.id), [8]);
  });

  test('초안을 읽는다', () {
    final draft = TrainingDraft.fromJson(
      trainingDraftJson(
        programs: [draftProgramJson(id: 31, nextSessionNo: 5)],
        programId: 31,
        goal: '목표',
        activityIds: [1],
        situationIds: [11],
      ),
    );

    expect(draft.programs[0].nextSessionNo, 5);
    expect(draft.programId, 31);
    expect(draft.goal, '목표');
    expect(draft.activityIds, [1]);
    expect(draft.situationIds, [11]);
  });

  test('기록에 교육 부분과 매장 칸의 값이 있으면 읽는다', () {
    final record = VisitRecord.fromJson(
      recordJson(
        training: trainingJson(
          programId: 31,
          programTitle: '입질 없는 미용',
          sessionNo: 4,
          activities: [
            {'id': 1, 'label': '매트'},
          ],
          reactions: [
            {'option_id': 11, 'label': '목욕', 'level': 3},
          ],
          tension: 0,
        ),
        fieldValues: [fieldValueJson(number: 10)],
      ),
    );

    expect(record.training!.sessionNo, 4);
    expect(record.training!.activities.single.label, '매트');
    expect(record.training!.reactions[0].level, 3);
    expect(record.training!.tension, 0);
    expect(record.fieldValues[0].number, 10.0);
    expect(record.fieldValues[0].section, FieldSection.grooming);
  });

  test('키가 없는 예전 응답은 교육 부분이 없고 칸 값이 비어 있다', () {
    final json = recordJson();
    expect(json.containsKey('training'), false);

    final record = VisitRecord.fromJson(json);
    expect(record.training, isNull);
    expect(record.fieldValues.isEmpty, true);
  });

  test('모르는 종류의 칸 값은 버린다', () {
    final record = VisitRecord.fromJson(
      recordJson(
        fieldValues: [
          fieldValueJson(fieldId: 7, kind: 'choice'),
          fieldValueJson(fieldId: 8, section: 'cage'),
          fieldValueJson(fieldId: 9, kind: 'text', text: '글'),
        ],
      ),
    );

    expect(record.fieldValues.map((v) => v.fieldId), [9]);
    expect(RecordFieldValue.tryParse('깨짐'), isNull);
  });

  test('기록 요청은 training·field_values 를 주지 않으면 키가 없다', () {
    final json = _input().toJson();

    expect(json.containsKey('training'), false);
    expect(json.containsKey('field_values'), false);
  });

  test('교육 부분을 빼면 training 이 null 로 실린다', () {
    final json = _input(training: const TrainingPatch.remove()).toJson();

    expect(json.containsKey('training'), true);
    expect(json['training'], isNull);
    expect(json.containsKey('field_values'), false);
  });

  test('교육 부분을 실으면 아홉 칸이 서버의 이름으로 실린다', () {
    final json = _input(
      training: const TrainingPatch.set(
        TrainingInput(
          programId: 31,
          goal: '목표',
          note: '메모',
          nextPlan: '다음',
          homework: '집',
          activityIds: [1, 3],
          reactions: [(optionId: 11, level: 3)],
          tension: 0,
          stopped: true,
        ),
      ),
    ).toJson();

    expect(json['training'], {
      'program_id': 31,
      'goal': '목표',
      'note': '메모',
      'next_plan': '다음',
      'homework': '집',
      'activity_ids': [1, 3],
      'reactions': [
        {'option_id': 11, 'level': 3},
      ],
      'tension': 0,
      'stopped': true,
    });
  });

  test('칸 값은 채운 칸 하나만 싣는다', () {
    final json = _input(
      fieldValues: const [
        FieldValueInput(fieldId: 7, number: 10.5),
        FieldValueInput(fieldId: 8, text: '글'),
        FieldValueInput(fieldId: 9, checked: true),
      ],
    ).toJson();

    expect(json['field_values'], [
      {'field_id': 7, 'number': 10.5},
      {'field_id': 8, 'text': '글'},
      {'field_id': 9, 'checked': true},
    ]);
    expect(_input(fieldValues: const []).toJson()['field_values'], isEmpty);
  });

  test('메뉴의 교육 표시를 읽고, 없으면 거짓이다', () {
    expect(Menu.fromJson(menuJson(isTraining: true)).isTraining, true);
    expect(Menu.fromJson(menuJson()).isTraining, false);
    final old = menuJson()..remove('is_training');
    expect(Menu.fromJson(old).isTraining, false);
  });
}
