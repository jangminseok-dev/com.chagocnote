/// 교육 기록(⑰) 입력 규칙 — 고른 것, 긴장 정도, 보낼 값, 매장 칸. Flutter 위젯을 쓰지 않는다.
/// 서버 규칙을 앱에서 먼저 확인하려는 것이다 — 최종 판단은 서버다.
library;

import '../../../l10n/app_strings.dart';
import '../api/record_models.dart';
import '../api/training_models.dart';
import '../api/visit_models.dart';
import 'record_rules.dart';

/// 상황 한 줄 — 수를 고르지 않았으면 [level] 이 null 이다.
typedef TrainingReactionEdit = ({int optionId, int? level});

/// 기록 화면에서 고르고 있는 교육 부분(글 칸은 컨트롤러가 들고 있어 여기 없다).
class TrainingEdit {
  const TrainingEdit({
    this.programId,
    this.activityIds = const [],
    this.reactions = const [],
    this.tension,
    this.tensionTouched = false,
    this.stopped = false,
  });

  final int? programId;
  final List<int> activityIds;
  final List<TrainingReactionEdit> reactions;
  final int? tension;

  /// 그날 전체를 손댔는가(비운 것도 손댄 것이다). 손대기 전에는 상황 가운데 가장 큰 수를 따라간다.
  final bool tensionTouched;
  final bool stopped;

  TrainingEdit _copy({
    int? programId,
    bool clearProgram = false,
    List<int>? activityIds,
    List<TrainingReactionEdit>? reactions,
    int? tension,
    bool clearTension = false,
    bool? tensionTouched,
    bool? stopped,
  }) => TrainingEdit(
    programId: clearProgram ? null : (programId ?? this.programId),
    activityIds: activityIds ?? this.activityIds,
    reactions: reactions ?? this.reactions,
    tension: clearTension ? null : (tension ?? this.tension),
    tensionTouched: tensionTouched ?? this.tensionTouched,
    stopped: stopped ?? this.stopped,
  );

  TrainingEdit withProgram(int? id) =>
      _copy(programId: id, clearProgram: id == null);

  TrainingEdit toggleActivity(int id) => _copy(
    activityIds: activityIds.contains(id)
        ? [
            for (final a in activityIds)
              if (a != id) a,
          ]
        : [...activityIds, id],
  );

  /// 없으면 수 없는 줄을 끝에 더하고, 있으면 뺀다.
  TrainingEdit toggleSituation(int id) => _copy(
    reactions: reactions.any((r) => r.optionId == id)
        ? [
            for (final r in reactions)
              if (r.optionId != id) r,
          ]
        : [...reactions, (optionId: id, level: null)],
  );

  /// 같은 수를 다시 누르면 수를 비운다 — 줄은 남는다.
  TrainingEdit withLevel(int optionId, int level) {
    if (!reactions.any((r) => r.optionId == optionId)) {
      return _copy(reactions: [...reactions, (optionId: optionId, level: level)]);
    }
    return _copy(
      reactions: [
        for (final r in reactions)
          if (r.optionId == optionId)
            (optionId: optionId, level: r.level == level ? null : level)
          else
            r,
      ],
    );
  }

  /// 보이는 수를 다시 누르면 비운다(저절로 따라온 수도 같다). 어느 쪽이든 손댄 것이다.
  TrainingEdit withTension(int level) => _copy(
    tension: level,
    clearTension: shownTension == level,
    tensionTouched: true,
  );

  TrainingEdit withStopped(bool value) => _copy(stopped: value);

  /// 손댔으면 고른 수, 아니면 상황 가운데 가장 큰 수. 수가 없으면 null.
  int? get shownTension {
    if (tensionTouched) return tension;
    int? top;
    for (final r in reactions) {
      final level = r.level;
      if (level != null && (top == null || level > top)) top = level;
    }
    return top;
  }
}

/// 저장된 교육 부분으로 연다 — 그날 전체나 상황의 수가 저장돼 있으면 손댄 것으로 보고,
/// 둘 다 없으면 아직 정하지 않은 것으로 본다(상황의 수를 고르면 따라온다).
TrainingEdit editOfSaved(RecordTraining saved) => TrainingEdit(
  programId: saved.programId,
  activityIds: [for (final a in saved.activities) a.id],
  reactions: [
    for (final r in saved.reactions) (optionId: r.optionId, level: r.level),
  ],
  tension: saved.tension,
  tensionTouched: saved.tension != null || saved.reactions.isNotEmpty,
  stopped: saved.stopped,
);

/// 초안으로 연다 — 프로그램만 이어 두고 고른 것은 없다.
TrainingEdit editOfDraft(TrainingDraft draft) =>
    TrainingEdit(programId: draft.programId);

/// 글 칸 넷의 글자.
typedef TrainingTexts = ({
  String goal,
  String note,
  String nextPlan,
  String homework,
});

/// 저장 요청에 싣는 교육 부분. 빈 글은 null, 수를 고르지 않은 상황 줄은 뺀다.
/// [tensionHidden](매장이 그날 전체 긴장 정도를 껐다)이면 손대지 않은 그날 전체는 상황의 가장 큰 수를
/// 따라 보내지 않고 null 이다 — 손댄 것과 저장된 값으로 연 것은 그대로 싣는다.
TrainingInput trainingInputOf(
  TrainingEdit edit,
  TrainingTexts texts, {
  bool tensionHidden = false,
}) => TrainingInput(
  programId: edit.programId,
  goal: noteOrNull(texts.goal),
  note: noteOrNull(texts.note),
  nextPlan: noteOrNull(texts.nextPlan),
  homework: noteOrNull(texts.homework),
  activityIds: [...edit.activityIds],
  reactions: [
    for (final r in edit.reactions)
      if (r.level != null) (optionId: r.optionId, level: r.level!),
  ],
  tension: tensionHidden && !edit.tensionTouched ? null : edit.shownTension,
  stopped: edit.stopped,
);

/// 고른 것·수·멈춤·글 가운데 하나라도 있으면 참 — 프로그램을 잇기만 한 것은 내용이 아니다.
bool hasTrainingContent(TrainingEdit edit, TrainingTexts texts) =>
    edit.activityIds.isNotEmpty ||
    edit.reactions.isNotEmpty ||
    edit.shownTension != null ||
    edit.stopped ||
    noteOrNull(texts.goal) != null ||
    noteOrNull(texts.note) != null ||
    noteOrNull(texts.nextPlan) != null ||
    noteOrNull(texts.homework) != null;

/// 칩으로 보일 항목. 끈 항목은 고른 것만 남기고, 양식에 없는데 고른 항목(지운 것)은
/// [savedLabels] 의 이름으로 끝에 더한다. [recent] 에 든 것이 그 순서로 앞에 오고, 나머지는 `position`·`id` 순이다.
List<TrainingOption> shownOptions(
  List<TrainingOption> all, {
  required List<int> recent,
  required Set<int> selected,
  required Map<int, String> savedLabels,
}) {
  final visible = [
    for (final o in all)
      if (!o.hidden || selected.contains(o.id)) o,
  ];
  final byId = {for (final o in visible) o.id: o};
  final first = <TrainingOption>[];
  for (final id in recent) {
    final o = byId[id];
    if (o != null && !first.contains(o)) first.add(o);
  }
  final rest = [
    for (final o in visible)
      if (!first.contains(o)) o,
  ]..sort((a, b) {
    final byPosition = a.position.compareTo(b.position);
    return byPosition != 0 ? byPosition : a.id.compareTo(b.id);
  });
  final known = {for (final o in all) o.id};
  final removed = <TrainingOption>[];
  for (final id in selected) {
    final label = savedLabels[id];
    if (!known.contains(id) && label != null) {
      removed.add(
        TrainingOption(id: id, code: null, label: label, position: 0, hidden: false),
      );
    }
  }
  removed.sort((a, b) => a.id.compareTo(b.id));
  return [...first, ...rest, ...removed];
}

/// 방문 상세가 교육 부분을 저절로 여는가 — 아이가 있고, 기록이 비었고, 예약한 메뉴에 교육 메뉴가 있다.
bool opensByMenu(VisitDetail detail, List<Menu> menus) {
  if (detail.visit.pet == null || !isBlankRecord(detail.record)) return false;
  final training = {
    for (final m in menus)
      if (m.isTraining) m.menuId,
  };
  return detail.visit.menus.any((m) => training.contains(m.menuId));
}

/// 초안이 이어 둔 프로그램의 `'{제목} {n}회차'`. 없으면 null.
String? draftProgramLine(TrainingDraft? draft) {
  if (draft == null || draft.programId == null) return null;
  for (final p in draft.programs) {
    if (p.id == draft.programId) {
      return '${p.title} ${AppStrings.trainingSession(p.nextSessionNo)}';
    }
  }
  return null;
}

final _numberPattern = RegExp(r'^\d+(\.\d)?$');

/// 수 칸의 글자를 읽는다. 0~99999, 소수 한 자리까지 — 아니면 null.
double? parseFieldNumber(String text) {
  final trimmed = text.trim();
  if (!_numberPattern.hasMatch(trimmed)) return null;
  final value = double.tryParse(trimmed);
  if (value == null || value < 0 || value > 99999) return null;
  return value;
}

/// 수를 칸에 적을 글자로 — 정수면 소수 없이.
String fieldNumberText(double value) =>
    value == value.truncateToDouble() ? value.toInt().toString() : value.toString();

/// 매장 칸의 편집 값. 글·수 칸은 적은 글자, 체크 칸은 켠 칸의 ID.
typedef FieldEdits = ({Map<int, String> texts, Set<int> checked});

/// 저장된 값으로 채운 처음 값.
FieldEdits fieldEditsOf(VisitRecord? record) {
  final texts = <int, String>{};
  final checked = <int>{};
  for (final v in record?.fieldValues ?? const <RecordFieldValue>[]) {
    switch (v.kind) {
      case FieldKind.text:
        if (v.text != null) texts[v.fieldId] = v.text!;
      case FieldKind.number:
        if (v.number != null) texts[v.fieldId] = fieldNumberText(v.number!);
      case FieldKind.check:
        if (v.checked == true) checked.add(v.fieldId);
    }
  }
  return (texts: texts, checked: checked);
}

List<RecordField> _shownFields(TrainingForm form, bool trainingOpen) => [
  ...form.groomingFields,
  if (trainingOpen) ...form.trainingFields,
];

/// 수 칸인데 읽을 수 없는 글자가 든 칸.
Set<int> badNumberFields(
  TrainingForm form,
  FieldEdits edits, {
  required bool trainingOpen,
}) => {
  for (final f in _shownFields(form, trainingOpen))
    if (f.kind == FieldKind.number &&
        (edits.texts[f.id] ?? '').trim().isNotEmpty &&
        parseFieldNumber(edits.texts[f.id]!) == null)
      f.id,
};

/// 저장 요청에 싣는 매장 칸의 값. 모르면(null) 키를 싣지 않는다.
///
/// 양식을 읽지 못했으면 null. 양식의 칸이 하나도 없고 저장된 값도 없으면 null.
/// 아니면 미용 부분의 칸(교육 부분의 칸은 [trainingOpen] 일 때만)의 채운 값과, 양식에 없는 칸(지운 칸)의
/// 저장된 값을 그대로(교육 부분의 것은 [trainingOpen] 일 때만) 싣는다.
List<FieldValueInput>? fieldValueInputs({
  required TrainingForm? form,
  required VisitRecord? record,
  required FieldEdits edits,
  required bool trainingOpen,
}) {
  if (form == null) return null;
  final saved = record?.fieldValues ?? const <RecordFieldValue>[];
  final all = [...form.groomingFields, ...form.trainingFields];
  if (all.isEmpty && saved.isEmpty) return null;

  final inputs = <FieldValueInput>[];
  for (final f in _shownFields(form, trainingOpen)) {
    switch (f.kind) {
      case FieldKind.text:
        final text = noteOrNull(edits.texts[f.id] ?? '');
        if (text != null) inputs.add(FieldValueInput(fieldId: f.id, text: text));
      case FieldKind.number:
        final number = parseFieldNumber(edits.texts[f.id] ?? '');
        if (number != null) {
          inputs.add(FieldValueInput(fieldId: f.id, number: number));
        }
      case FieldKind.check:
        if (edits.checked.contains(f.id)) {
          inputs.add(FieldValueInput(fieldId: f.id, checked: true));
        }
    }
  }
  final known = {for (final f in all) f.id};
  for (final v in saved) {
    if (known.contains(v.fieldId)) continue;
    if (v.section == FieldSection.training && !trainingOpen) continue;
    inputs.add(
      FieldValueInput(
        fieldId: v.fieldId,
        text: v.text,
        number: v.number,
        checked: v.checked,
      ),
    );
  }
  return inputs;
}
