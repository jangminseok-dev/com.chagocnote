import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../core/proxy/speech_recognizer.dart';
import '../../../design/widgets/dictation_text_editing_controller.dart';
import '../api/record_models.dart';
import '../api/training_models.dart';
import '../state/dictation.dart';
import '../state/training_rules.dart';

/// 받아쓰는 글 칸 하나 — 컨트롤러·포커스·받아쓰기 세션. 기록 화면의 여섯 글 칸이 같은 모양이다.
class DictationSlot {
  DictationSlot(SpeechRecognizer recognizer, {required int maxLength})
    : controller = DictationTextEditingController(),
      focus = FocusNode() {
    dictation = Dictation(
      recognizer: recognizer,
      controller: controller,
      maxLength: maxLength,
    );
  }

  final DictationTextEditingController controller;
  final FocusNode focus;
  late final Dictation dictation;

  /// 오류 알림을 듣고, 다른 칸을 눌러 포커스가 옮겨 가면 끝낸다. stop 이 아니라 cancel 인 까닭: stop 뒤
  /// 네이티브의 늦은 결과가 곧 시작할 다른 칸에 섞일 수 있다. 듣는 중일 때만 — 끝난 칸의 cancel 도
  /// 네이티브에 가므로, 마이크가 옮긴 포커스로 부르면 방금 시작한 다른 칸의 세션을 끊는다.
  void listen(VoidCallback onDictation) {
    dictation.addListener(onDictation);
    focus.addListener(() {
      if (!focus.hasFocus && dictation.listening) {
        unawaited(dictation.cancel());
      }
    });
  }

  void dispose() {
    dictation.dispose();
    focus.dispose();
    controller.dispose();
  }
}

/// 기록 화면이 든 교육 부분의 상태 — 열림 여부, 고르는 것, 글 칸 넷, 매장 칸의 값.
/// 닫혀 있어도 글 칸의 컨트롤러는 살아 있다. 글·값을 출력하지 않는다.
class RecordTrainingState {
  RecordTrainingState(SpeechRecognizer recognizer)
    : goal = DictationSlot(recognizer, maxLength: 300),
      note = DictationSlot(recognizer, maxLength: 1000),
      nextPlan = DictationSlot(recognizer, maxLength: 300),
      homework = DictationSlot(recognizer, maxLength: 500);

  final DictationSlot goal;
  final DictationSlot note;
  final DictationSlot nextPlan;
  final DictationSlot homework;

  List<DictationSlot> get slots => [goal, note, nextPlan, homework];

  /// 화면이 동기화를 마친 양식 — 요청은 프로바이더의 지금 값이 아니라 이것만 본다. 아직 없으면 null.
  TrainingForm? form;

  /// 양식을 처음 동기화할 때 저장된 교육 부분이 있었는가. 닫고 저장하면 지울지를 이것으로 정한다
  /// (그 뒤 상세가 다시 읽혀 생긴 교육 부분은 이 기기가 본 적이 없다).
  bool hadSaved = false;

  /// 처음 열지 닫아 둘지 정했다 — 한 번만 정하고 양식이 다시 읽혀도 적던 것을 덮지 않는다.
  bool decided = false;
  bool open = false;
  TrainingEdit edit = const TrainingEdit();

  /// 이 화면이 마지막으로 본 서버의 프로그램 연결 — 처음 연 저장된 교육 부분의 것, 버전 충돌로 다시 읽었으면 그때의 것.
  int? seenProgramId;

  /// 이 화면에서 더한 항목의 이름 — 양식을 다시 읽는 것을 기다리지 않고 칩이 보이게 한다.
  final addedLabels = <int, String>{};

  /// 이 화면에서 만든 프로그램의 제목 — 초안을 다시 읽는 것을 기다리지 않고 프로그램 줄에 보이게 한다.
  final createdPrograms = <int, String>{};

  /// 초안을 기다리는 중 — 닫힌 줄을 눌렀거나, 열린 채 초안을 모르고 프로그램 줄을 눌렀다.
  bool opening = false;

  /// 매장 칸 — 글·수 칸의 컨트롤러와 켠 체크 칸. 양식에 없는 칸의 것만 새로 만든다.
  final fieldControllers = <int, TextEditingController>{};
  final checked = <int>{};
  Set<int> badNumbers = const {};

  /// 매장 칸마다의 자리 — 틀린 수 칸으로 굴릴 때 쓴다.
  final fieldKeys = <int, GlobalKey>{};

  TrainingTexts get texts => (
    goal: goal.controller.text,
    note: note.controller.text,
    nextPlan: nextPlan.controller.text,
    homework: homework.controller.text,
  );

  void openWith(TrainingEdit start, {String goalText = ''}) {
    decided = true;
    open = true;
    edit = start;
    goal.controller.text = goalText;
  }

  /// 저장된 교육 부분의 글로 연다.
  void openSaved(RecordTraining saved) {
    // 화면에 열린 저장된 교육 부분은 이 기기가 본 것이다 — 빼고 저장하면 지운다.
    hadSaved = true;
    openWith(editOfSaved(saved), goalText: saved.goal ?? '');
    seenProgramId = saved.programId;
    note.controller.text = saved.note ?? '';
    nextPlan.controller.text = saved.nextPlan ?? '';
    homework.controller.text = saved.homework ?? '';
  }

  /// 버전 충돌로 다시 읽은 서버의 교육 부분이 다른 프로그램에 이어져 있으면(다른 기기가 프로그램을 만들며 이었다)
  /// 그 연결을 따른다 — 이 화면에서 프로그램을 바꾸지 않았을 때만이다(미룬 것 529). 적던 글·고른 것은 그대로다.
  /// 따랐으면 참.
  bool followServerProgram(RecordTraining? server) {
    if (!open || server == null || server.programId == seenProgramId) return false;
    final untouched = edit.programId == seenProgramId;
    seenProgramId = server.programId;
    if (!untouched) return false;
    edit = edit.withProgram(server.programId);
    return true;
  }

  /// 초안으로 연다. 매장이 끈 목표([goalHidden])에는 초안의 목표를 넣지 않는다 — 보이지 않는 칸에
  /// 지난 회차의 글이 들어가 그대로 저장되지 않게.
  void openDraft(TrainingDraft draft, {bool goalHidden = false}) => openWith(
    editOfDraft(draft),
    goalText: goalHidden ? '' : draft.goal ?? '',
  );

  /// 닫고 글 칸 넷을 비운다. 듣던 칸은 cancel(회색 글은 굳혀 두고 비운다).
  void close() {
    open = false;
    edit = const TrainingEdit();
    for (final s in slots) {
      if (s.dictation.listening) unawaited(s.dictation.cancel());
      s.controller.clear();
    }
  }

  /// 양식의 매장 칸 가운데 컨트롤러가 없는 칸의 것을 만든다. 처음 값은 저장된 값이다.
  void syncFields(TrainingForm form, VisitRecord? record) {
    final initial = fieldEditsOf(record);
    for (final f in [...form.groomingFields, ...form.trainingFields]) {
      switch (f.kind) {
        case FieldKind.check:
          if (!_known.contains(f.id) && initial.checked.contains(f.id)) {
            checked.add(f.id);
          }
        case FieldKind.text || FieldKind.number:
          fieldControllers.putIfAbsent(
            f.id,
            () => TextEditingController(text: initial.texts[f.id] ?? ''),
          );
      }
      fieldKeys.putIfAbsent(f.id, GlobalKey.new);
      _known.add(f.id);
    }
  }

  final _known = <int>{};

  FieldEdits get fieldEdits => (
    texts: {for (final e in fieldControllers.entries) e.key: e.value.text},
    checked: {...checked},
  );

  void dispose() {
    for (final s in slots) {
      s.dispose();
    }
    for (final c in fieldControllers.values) {
      c.dispose();
    }
  }
}
