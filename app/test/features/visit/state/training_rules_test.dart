import 'package:chagocnote/features/visit/api/record_models.dart';
import 'package:chagocnote/features/visit/api/training_models.dart';
import 'package:chagocnote/features/visit/api/visit_models.dart';
import 'package:chagocnote/features/visit/state/training_rules.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/visit_fixtures.dart';

const _empty = (goal: '', note: '', nextPlan: '', homework: '');

TrainingOption _o(int id, String label, int position, {bool hidden = false}) =>
    TrainingOption.fromJson({'id': id, 'code': null, 'label': label, 'position': position, 'hidden': hidden});

VisitDetail _detail({Map<String, dynamic>? record, bool ownerOnly = false, List<int> menuIds = const [1]}) =>
    VisitDetail.fromJson(
      visitDetailJson(
        visit: visitJson(
          ownerOnly: ownerOnly,
          menus: [for (final id in menuIds) menuBriefJson(menuId: id, name: '메뉴$id')],
        ),
        record: record,
      ),
    );

final _menus = [
  Menu.fromJson(menuJson(menuId: 1, name: '교육', isTraining: true)),
  Menu.fromJson(menuJson(menuId: 2, name: '목욕')),
];

TrainingForm _form({List<Map<String, dynamic>> grooming = const [], List<Map<String, dynamic>> training = const []}) =>
    TrainingForm.fromJson(trainingFormJson(groomingFields: grooming, trainingFields: training));

VisitRecord _record(List<Map<String, dynamic>> values) => VisitRecord.fromJson(recordJson(fieldValues: values));

void main() {
  test('그날 전체는 손대기 전에 상황 가운데 가장 큰 수를 따라간다', () {
    var edit = const TrainingEdit();
    expect(edit.shownTension, isNull);

    edit = edit.toggleSituation(11).toggleSituation(12);
    expect(edit.shownTension, isNull);

    edit = edit.withLevel(11, 3).withLevel(12, 4);
    expect(edit.shownTension, 4);
    expect(edit.tensionTouched, false);
  });

  test('그날 전체를 고르면 상황이 바뀌어도 그대로다', () {
    final edit = const TrainingEdit().toggleSituation(11).withTension(2).withLevel(11, 5);

    expect(edit.shownTension, 2);
  });

  test('고른 수를 다시 누르면 비우고, 비운 것도 손댄 것이다', () {
    final edit = const TrainingEdit().toggleSituation(11).withLevel(11, 5).withTension(2).withTension(2);

    expect(edit.tension, isNull);
    expect(edit.tensionTouched, true);
    expect(edit.shownTension, isNull);
  });

  test('저절로 따라온 수를 누르면 비운다', () {
    final followed = const TrainingEdit().toggleSituation(11).withLevel(11, 3);
    expect(followed.shownTension, 3);

    final edit = followed.withTension(3);

    expect(edit.shownTension, isNull);
    expect(edit.tensionTouched, true);
  });

  test('0 을 고르면 0 이다', () {
    expect(const TrainingEdit().withTension(0).shownTension, 0);
    expect(const TrainingEdit().toggleSituation(11).withLevel(11, 0).shownTension, 0);
  });

  test('상황을 누르면 수 없는 줄이 생기고 다시 누르면 줄이 사라진다', () {
    var edit = const TrainingEdit().toggleSituation(11).toggleSituation(12);
    expect(edit.reactions, [(optionId: 11, level: null), (optionId: 12, level: null)]);

    edit = edit.toggleSituation(11);
    expect(edit.reactions, [(optionId: 12, level: null)]);
  });

  test('상황의 같은 수를 다시 누르면 수만 비고 줄은 남는다', () {
    final edit = const TrainingEdit().toggleSituation(11).withLevel(11, 3).withLevel(11, 3);

    expect(edit.reactions, [(optionId: 11, level: null)]);
  });

  test('저장된 것에 상황의 수가 있으면 손댄 것으로 본다', () {
    final saved = RecordTraining.fromJson(
      trainingJson(
        reactions: [
          {'option_id': 11, 'label': '목욕', 'level': 3},
        ],
        activities: [
          {'id': 1, 'label': '매트'},
        ],
        programId: 31,
        stopped: true,
      ),
    );
    final edit = editOfSaved(saved);

    expect(edit.tensionTouched, true);
    expect(edit.shownTension, isNull);
    expect(edit.programId, 31);
    expect(edit.activityIds, [1]);
    expect(edit.reactions, [(optionId: 11, level: 3)]);
    expect(edit.stopped, true);
  });

  test('저장된 것에 상황도 전체도 없으면 다시 열어 상황의 수를 고를 때 따라온다', () {
    final saved = RecordTraining.fromJson(
      trainingJson(
        activities: [
          {'id': 1, 'label': '매트'},
        ],
      ),
    );

    final edit = editOfSaved(saved).toggleSituation(11).withLevel(11, 3);

    expect(edit.shownTension, 3);
  });

  test('초안으로 열면 프로그램만 이어져 있고 고른 것은 없다', () {
    final edit = editOfDraft(
      TrainingDraft.fromJson(trainingDraftJson(programId: 31, activityIds: [1], situationIds: [11], goal: '목표')),
    );

    expect(edit.programId, 31);
    expect(edit.activityIds, isEmpty);
    expect(edit.reactions, isEmpty);
    expect(edit.tensionTouched, false);
    expect(edit.shownTension, isNull);
  });

  test('보낼 값 — 빈 글은 null, 수 없는 상황 줄은 빠진다', () {
    final edit = const TrainingEdit(programId: 31)
        .toggleActivity(1)
        .toggleSituation(11)
        .toggleSituation(12)
        .withLevel(12, 4)
        .withStopped(true);
    final input = trainingInputOf(edit, (goal: '  목표 ', note: '   ', nextPlan: '', homework: '집'));

    expect(input.programId, 31);
    expect(input.goal, '목표');
    expect(input.note, isNull);
    expect(input.nextPlan, isNull);
    expect(input.homework, '집');
    expect(input.activityIds, [1]);
    expect(input.reactions, [(optionId: 12, level: 4)]);
    expect(input.tension, 4);
    expect(input.stopped, true);
  });

  test('보낼 값 — 긴장 정도를 끈 매장은 손대지 않은 그날 전체를 상황의 가장 큰 수로 보내지 않는다', () {
    final followed = const TrainingEdit().toggleSituation(11).withLevel(11, 4);
    expect(followed.shownTension, 4);

    expect(trainingInputOf(followed, _empty, tensionHidden: true).tension, isNull);
    expect(trainingInputOf(followed, _empty).tension, 4, reason: '켠 매장은 그대로 따라간다');
    // 손댄 것(끄기 전에 고른 것)은 그대로다.
    expect(trainingInputOf(followed.withTension(2), _empty, tensionHidden: true).tension, 2);
  });

  test('보낼 값 — 긴장 정도를 꺼도 저장된 값으로 연 것은 그 값을 다시 싣는다', () {
    final saved = RecordTraining.fromJson(
      trainingJson(
        reactions: [
          {'option_id': 11, 'label': '목욕', 'level': 3},
        ],
        tension: 5,
      ),
    );

    expect(trainingInputOf(editOfSaved(saved), _empty, tensionHidden: true).tension, 5);
  });

  test('프로그램만 이은 것은 내용이 아니다', () {
    const linked = TrainingEdit(programId: 31);

    expect(hasTrainingContent(linked, _empty), false);
    expect(hasTrainingContent(linked.toggleActivity(1), _empty), true);
    expect(hasTrainingContent(linked, (goal: '목표', note: '', nextPlan: '', homework: '')), true);
    expect(hasTrainingContent(linked.withTension(0), _empty), true);
    expect(hasTrainingContent(linked.withStopped(true), _empty), true);
  });

  test('보일 항목 — 지난 회차에 고른 것이 앞에 온다', () {
    final all = [_o(1, '매트', 1), _o(2, '욕조', 2), _o(3, '놀이', 3)];
    final shown = shownOptions(all, recent: [3, 1], selected: {}, savedLabels: {});

    expect(shown.map((o) => o.label), ['놀이', '매트', '욕조']);
  });

  test('보일 항목 — 끈 항목은 고른 것만, 지운 항목은 저장된 이름으로 남는다', () {
    final all = [_o(1, '매트', 1), _o(2, '욕조', 2, hidden: true), _o(3, '놀이', 3, hidden: true)];

    expect(shownOptions(all, recent: [2], selected: {}, savedLabels: {}).map((o) => o.id), [1]);

    final shown = shownOptions(all, recent: [], selected: {3, 9}, savedLabels: {3: '놀이', 9: '지운 것'});
    expect(shown.map((o) => o.id), [1, 3, 9]);
    expect(shown.last.label, '지운 것');
  });

  test('메뉴로 여는 것은 아이가 있고 기록이 비었고 교육 메뉴가 있을 때다', () {
    expect(opensByMenu(_detail(), _menus), true);
    expect(opensByMenu(_detail(menuIds: [2]), _menus), false);
    expect(opensByMenu(_detail(ownerOnly: true), _menus), false);
    expect(opensByMenu(_detail(record: recordJson(weightKg: 4.2)), _menus), false);
    expect(opensByMenu(_detail(record: recordJson()), _menus), true);
  });

  test('수 칸 — 0, 99999, 10.5 는 읽고 100000, 1.25, 글자는 읽지 못한다', () {
    expect(parseFieldNumber('0'), 0);
    expect(parseFieldNumber('99999'), 99999);
    expect(parseFieldNumber('10.5'), 10.5);
    expect(parseFieldNumber('100000'), isNull);
    expect(parseFieldNumber('1.25'), isNull);
    expect(parseFieldNumber('열'), isNull);
    expect(parseFieldNumber(''), isNull);
    expect(fieldNumberText(10), '10');
    expect(fieldNumberText(10.5), '10.5');
  });

  test('칸 값 — 양식을 읽지 못했으면 보내지 않는다', () {
    final record = _record([fieldValueJson(number: 10)]);

    expect(
      fieldValueInputs(form: null, record: record, edits: fieldEditsOf(record), trainingOpen: true),
      isNull,
    );
  });

  test('칸 값 — 칸도 저장된 값도 없으면 보내지 않는다', () {
    expect(
      fieldValueInputs(form: _form(), record: null, edits: fieldEditsOf(null), trainingOpen: true),
      isNull,
    );
    expect(
      fieldValueInputs(form: _form(), record: _record(const []), edits: fieldEditsOf(null), trainingOpen: false),
      isNull,
    );
  });

  test('칸 값 — 교육 부분이 닫혀 있으면 교육 부분의 칸 값은 싣지 않는다', () {
    final form = _form(
      grooming: [recordFieldJson(id: 7, kind: 'text')],
      training: [recordFieldJson(id: 8, kind: 'text')],
    );
    const edits = (texts: {7: '가', 8: '나'}, checked: <int>{});

    List<int> ids(bool open) => [
      for (final v in fieldValueInputs(form: form, record: null, edits: edits, trainingOpen: open)!) v.fieldId,
    ];
    expect(ids(false), [7]);
    expect(ids(true), [7, 8]);
  });

  test('칸 값 — 지운 칸의 저장된 값은 그대로 싣는다', () {
    // 양식에는 7 만 있고, 저장된 값에는 지운 칸 5(미용)·6(교육)이 있다.
    final record = _record([
      fieldValueJson(fieldId: 7, kind: 'text', text: '가'),
      fieldValueJson(fieldId: 5, kind: 'number', number: 2.5),
      fieldValueJson(fieldId: 6, section: 'training', kind: 'check', checked: true),
    ]);
    final form = _form(grooming: [recordFieldJson(id: 7, kind: 'text')]);
    final edits = fieldEditsOf(record);

    final open = fieldValueInputs(form: form, record: record, edits: edits, trainingOpen: true)!;
    expect(open.map((v) => v.toJson()), [
      {'field_id': 7, 'text': '가'},
      {'field_id': 5, 'number': 2.5},
      {'field_id': 6, 'checked': true},
    ]);

    final closed = fieldValueInputs(form: form, record: record, edits: edits, trainingOpen: false)!;
    expect(closed.map((v) => v.fieldId), [7, 5]);
  });

  test('칸 값 — 끈 체크는 싣지 않고 켠 체크는 true 다', () {
    final form = _form(
      grooming: [recordFieldJson(id: 7, kind: 'check'), recordFieldJson(id: 8, kind: 'check')],
    );
    const edits = (texts: <int, String>{}, checked: {7});
    final inputs = fieldValueInputs(form: form, record: null, edits: edits, trainingOpen: false)!;

    expect(inputs.map((v) => v.toJson()), [
      {'field_id': 7, 'checked': true},
    ]);
  });

  test('수 칸 — 읽을 수 없는 글자가 든 칸을 알려 준다', () {
    final form = _form(
      grooming: [recordFieldJson(id: 7), recordFieldJson(id: 8), recordFieldJson(id: 9, kind: 'text')],
      training: [recordFieldJson(id: 10)],
    );
    const edits = (texts: {7: '열', 8: '', 9: '열', 10: '1.25'}, checked: <int>{});

    expect(badNumberFields(form, edits, trainingOpen: false), {7});
    expect(badNumberFields(form, edits, trainingOpen: true), {7, 10});
  });

  test('저장된 값으로 처음 값을 채운다', () {
    final edits = fieldEditsOf(
      _record([
        fieldValueJson(fieldId: 7, number: 10),
        fieldValueJson(fieldId: 8, kind: 'text', text: '글'),
        fieldValueJson(fieldId: 9, kind: 'check', checked: true),
      ]),
    );

    expect(edits.texts, {7: '10', 8: '글'});
    expect(edits.checked, {9});
  });

  test('초안의 프로그램 줄', () {
    final draft = TrainingDraft.fromJson(
      trainingDraftJson(programs: [draftProgramJson(id: 31, title: '입질 없는 미용', nextSessionNo: 5)], programId: 31),
    );

    expect(draftProgramLine(draft), '입질 없는 미용 5회차');
    expect(draftProgramLine(null), isNull);
    expect(draftProgramLine(TrainingDraft.fromJson(trainingDraftJson())), isNull);
  });
}
