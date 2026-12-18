import 'package:chagocnote/design/app_theme.dart';
import 'package:chagocnote/design/tokens/app_colors.dart';
import 'package:chagocnote/design/widgets/app_choice_chip.dart';
import 'package:chagocnote/design/widgets/app_sheet_action.dart';
import 'package:chagocnote/design/widgets/app_switch.dart';
import 'package:chagocnote/design/widgets/pressable.dart';
import 'package:chagocnote/features/visit/api/record_models.dart';
import 'package:chagocnote/features/visit/api/training_models.dart';
import 'package:chagocnote/features/visit/screens/record_field_inputs.dart';
import 'package:chagocnote/features/visit/screens/record_training_section.dart';
import 'package:chagocnote/features/visit/state/training_rules.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/visit_fixtures.dart';

/// 화면을 높게(폭은 [width]) 잡아 스크롤 없이 다 보이게 한다.
void _view(WidgetTester tester, {double width = 390, double height = 3000}) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

class _Slots {
  final goal = TextEditingController();
  final note = TextEditingController();
  final nextPlan = TextEditingController();
  final homework = TextEditingController();
  final focus = [for (var i = 0; i < 4; i++) FocusNode()];

  TrainingTextSlot slot(TextEditingController c, int i, String name) =>
      TrainingTextSlot(
        controller: c,
        focusNode: focus[i],
        mic: SizedBox(key: ValueKey('mic-$name'), width: 44, height: 44),
      );
}

/// 상태(edit)를 테스트가 들고 [RecordTrainingSection] 을 띄운다.
Future<void> _pump(
  WidgetTester tester, {
  TrainingForm? form,
  TrainingDraft? draft,
  RecordTraining? saved,
  TrainingEdit edit = const TrainingEdit(),
  bool enabled = true,
  List<TrainingEdit>? changes,
  VoidCallback? onRemove,
  List<TrainingList>? added,
  Widget? fields,
  double width = 390,
  double height = 3000,
  VoidCallback? onCreateProgram,
  Future<TrainingDraft?> Function()? onLoadDraft,
  ValueChanged<int>? onOpenProgram,
  Map<int, String> createdPrograms = const {},
}) async {
  _view(tester, width: width, height: height);
  final slots = _Slots();
  var current = edit;
  await tester.pumpWidget(
    MaterialApp(
      theme: appTheme(),
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => SingleChildScrollView(
            child: RecordTrainingSection(
              form: form ?? TrainingForm.fromJson(trainingFormJson()),
              draft: draft,
              saved: saved,
              edit: current,
              onChanged: enabled
                  ? (next) => setState(() {
                      current = next;
                      changes?.add(next);
                    })
                  : null,
              onRemove: enabled ? (onRemove ?? () {}) : null,
              onAddOption: enabled
                  ? (list) async {
                      added?.add(list);
                    }
                  : null,
              goal: slots.slot(slots.goal, 0, 'goal'),
              note: slots.slot(slots.note, 1, 'note'),
              nextPlan: slots.slot(slots.nextPlan, 2, 'nextPlan'),
              homework: slots.slot(slots.homework, 3, 'homework'),
              fields: fields,
              onCreateProgram: enabled ? (onCreateProgram ?? () {}) : null,
              onLoadDraft: enabled ? onLoadDraft : null,
              onOpenProgram: enabled ? (onOpenProgram ?? (_) {}) : null,
              createdPrograms: createdPrograms,
            ),
          ),
        ),
      ),
    ),
  );
}

TrainingDraft _draft({
  List<Map<String, dynamic>> programs = const [],
  int? programId,
  List<int> activityIds = const [],
  List<int> situationIds = const [],
}) => TrainingDraft.fromJson(
  trainingDraftJson(
    programs: programs,
    programId: programId,
    activityIds: activityIds,
    situationIds: situationIds,
  ),
);

Finder _chip(String label) => find.widgetWithText(Pressable, label);
/// [who] 는 상황의 ID 또는 `tension`(그날 전체).
Finder _level(String who, int value) => find.byKey(ValueKey('level-$who-$value'));

/// 수 칸이 잉크로 채워져 골라졌는가.
bool _picked(WidgetTester tester, Finder cell) {
  final box = tester
      .widgetList<Container>(
        find.descendant(of: cell, matching: find.byType(Container)),
      )
      .map((c) => c.decoration)
      .whereType<BoxDecoration>()
      .first;
  return box.color == AppColors.ink;
}

bool _chipPicked(WidgetTester tester, String label) {
  final box = tester
      .widgetList<Container>(
        find.descendant(
          of: find.widgetWithText(AppChoiceChip, label),
          matching: find.byType(Container),
        ),
      )
      .map((c) => c.decoration)
      .whereType<BoxDecoration>()
      .single;
  return box.color == AppColors.ink;
}

double _top(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

/// 떠 있는 시트의 줄 글자 — 위에서부터.
List<String> _sheetRows(WidgetTester tester) => [
  for (final a in tester.widgetList<AppSheetAction>(
    find.byType(AppSheetAction),
  ))
    a.note == null ? a.label : '${a.label}, ${a.note}',
];

TrainingForm _formWith({
  List<Map<String, dynamic>>? fields,
  List<Map<String, dynamic>>? activities,
  List<Map<String, dynamic>>? situations,
  List<Map<String, dynamic>> trainingFields = const [],
}) => TrainingForm.fromJson(
  trainingFormJson(
    fields: fields,
    activities: activities,
    situations: situations,
    trainingFields: trainingFields,
  ),
);

List<Map<String, dynamic>> _fieldsWith(
  String code, {
  String? label,
  bool hidden = false,
  bool? reportVisible,
}) {
  final base = trainingFormJson()['fields'] as List;
  return [
    for (final f in base)
      if ((f as Map<String, dynamic>)['code'] == code)
        {
          ...f,
          'label': label ?? f['label'],
          'hidden': hidden,
          'report_visible': reportVisible ?? f['report_visible'],
        }
      else
        f,
  ];
}

Map<String, dynamic> _opt(int id, String label, int position,
        {bool hidden = false}) =>
    {'id': id, 'code': null, 'label': label, 'position': position, 'hidden': hidden};

void main() {
  testWidgets('칸이 설계의 순서로 놓인다', (tester) async {
    await _pump(
      tester,
      draft: _draft(programs: [draftProgramJson()], programId: 31),
      edit: const TrainingEdit(programId: 31).toggleSituation(11),
    );

    final order = [
      find.text(AppStrings.trainingTitle),
      find.text(AppStrings.trainingProgramLabel),
      find.text(AppStrings.trainingGoalLabel),
      find.text(AppStrings.trainingActivitiesLabel),
      find.text(AppStrings.trainingReactionsLabel),
      find.text(AppStrings.trainingTensionLabel),
      find.text(AppStrings.trainingStoppedLabel),
      find.text(AppStrings.trainingNoteLabel),
      find.text(AppStrings.trainingNextPlanLabel),
      find.text(AppStrings.trainingHomeworkLabel),
    ];
    final tops = [for (final f in order) _top(tester, f)];
    for (var i = 1; i < tops.length; i++) {
      expect(tops[i], greaterThan(tops[i - 1]), reason: '$i번째 칸의 자리');
    }
    expect(find.byKey(const ValueKey('mic-goal')), findsOneWidget);
    expect(find.byKey(const ValueKey('mic-homework')), findsOneWidget);
  });

  testWidgets('한 것 칩을 누르면 고르고 다시 누르면 푼다', (tester) async {
    final changes = <TrainingEdit>[];
    await _pump(tester, changes: changes);

    await tester.tap(_chip('매트'));
    await tester.pump();
    expect(changes.last.activityIds, [1]);
    expect(_chipPicked(tester, '매트'), true);

    await tester.tap(_chip('매트'));
    await tester.pump();
    expect(changes.last.activityIds, isEmpty);
    expect(_chipPicked(tester, '매트'), false);
  });

  testWidgets('상황 칩을 누르면 그 상황의 여섯 칸이 생긴다', (tester) async {
    await _pump(tester);
    expect(_level('11', 0), findsNothing);

    await tester.tap(_chip('목욕'));
    await tester.pump();

    for (var i = 0; i < 6; i++) {
      expect(_level('11', i), findsOneWidget);
      expect(_picked(tester, _level('11', i)), false);
    }
  });

  testWidgets('상황의 수를 고르면 그날 전체가 따라온다', (tester) async {
    await _pump(tester);
    await tester.tap(_chip('목욕'));
    await tester.pump();

    await tester.tap(_level('11', 3));
    await tester.pump();

    expect(_picked(tester, _level('11', 3)), true);
    expect(_picked(tester, _level('tension', 3)), true);
    expect(find.text('불안의 뜻'), findsOneWidget);
  });

  testWidgets('그날 전체를 직접 고르면 상황을 바꿔도 그대로다', (tester) async {
    await _pump(tester);
    await tester.tap(_chip('목욕'));
    await tester.pump();
    await tester.tap(_level('tension', 1));
    await tester.pump();

    await tester.tap(_level('11', 5));
    await tester.pump();

    expect(_picked(tester, _level('tension', 1)), true);
    expect(_picked(tester, _level('tension', 5)), false);
  });

  testWidgets('수를 길게 누르면 단계의 뜻이 시트로 보인다', (tester) async {
    await _pump(tester);
    expect(find.text(AppStrings.levelGuideTitle), findsNothing);

    await tester.longPress(_level('tension', 2));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.levelGuideTitle), findsOneWidget);
    expect(find.text('0 편안함'), findsOneWidget);
    expect(find.text('5 공격'), findsOneWidget);
    expect(find.text('공격의 뜻'), findsOneWidget);
  });

  testWidgets('끈 칸은 보이지 않는다', (tester) async {
    await _pump(tester, form: _formWith(fields: _fieldsWith('note', hidden: true)));

    expect(find.text(AppStrings.trainingNoteLabel), findsNothing);
    expect(find.byKey(const ValueKey('mic-note')), findsNothing);
    expect(find.text(AppStrings.trainingGoalLabel), findsOneWidget);
  });

  testWidgets('매장이 바꾼 칸 이름이 보인다', (tester) async {
    await _pump(tester, form: _formWith(fields: _fieldsWith('tension', label: 'FAS')));

    expect(find.text('FAS'), findsOneWidget);
    expect(find.text(AppStrings.trainingTensionLabel), findsNothing);
    expect(_level('tension', 0), findsOneWidget);
  });

  testWidgets('프로그램이 없으면 프로그램 줄이 프로그램 만들기이고 누르면 만들기를 부른다', (tester) async {
    var created = 0;
    await _pump(tester, draft: _draft(), onCreateProgram: () => created++);

    expect(find.text(AppStrings.trainingProgramLabel), findsOneWidget);
    expect(find.text(AppStrings.programCreateShort), findsOneWidget);
    expect(find.text(AppStrings.trainingProgramNone), findsNothing);

    await tester.tap(find.text(AppStrings.programCreateShort));
    await tester.pumpAndSettle();

    expect(created, 1);
    expect(
      find.byType(AppSheetAction),
      findsNothing,
      reason: '고르기 시트를 거치지 않는다',
    );
  });

  testWidgets('고르기 시트의 차례 — 진행 중, 잇지 않음, 프로그램 보기, 프로그램 만들기', (tester) async {
    var created = 0;
    final opened = <int>[];
    await _pump(
      tester,
      draft: _draft(
        programs: [
          draftProgramJson(),
          draftProgramJson(id: 32, title: '산책 교육', nextSessionNo: 2),
        ],
        programId: 31,
      ),
      edit: const TrainingEdit(programId: 31),
      onCreateProgram: () => created++,
      onOpenProgram: opened.add,
    );

    await tester.tap(find.bySemanticsLabel('입질 없는 미용, 5회차'));
    await tester.pumpAndSettle();
    expect(_sheetRows(tester), [
      '입질 없는 미용, 5회차',
      '산책 교육, 2회차',
      AppStrings.trainingProgramNone,
      AppStrings.programView,
      AppStrings.programCreateShort,
    ]);
    await tester.tap(find.text(AppStrings.programView));
    await tester.pumpAndSettle();
    expect(opened, [31]);
    expect(find.byType(AppSheetAction), findsNothing);

    await tester.tap(find.bySemanticsLabel('입질 없는 미용, 5회차'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.programCreateShort));
    await tester.pumpAndSettle();
    expect(created, 1);
    expect(find.byType(AppSheetAction), findsNothing);

    // 이어져 있지 않으면 프로그램 보기가 없다.
    await tester.tap(find.bySemanticsLabel('입질 없는 미용, 5회차'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.trainingProgramNone));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.trainingProgramNone));
    await tester.pumpAndSettle();
    expect(_sheetRows(tester), [
      '입질 없는 미용, 5회차',
      '산책 교육, 2회차',
      AppStrings.trainingProgramNone,
      AppStrings.programCreateShort,
    ]);
  });

  testWidgets('끝낸 프로그램에 이어진 기록 — 잇지 않음을 골랐다가 그 프로그램으로 되돌릴 수 있다', (
    tester,
  ) async {
    final changes = <TrainingEdit>[];
    // 32 는 끝낸 프로그램이라 초안의 진행 중 목록에 없다.
    final saved = RecordTraining.fromJson(
      trainingJson(programId: 32, programTitle: '산책 교육', sessionNo: 3),
    );
    await _pump(
      tester,
      draft: _draft(programs: [draftProgramJson()]),
      saved: saved,
      edit: editOfSaved(saved),
      changes: changes,
    );
    expect(find.bySemanticsLabel('산책 교육, 3회차'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('산책 교육, 3회차'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.trainingProgramNone));
    await tester.pumpAndSettle();
    expect(changes.last.programId, isNull);

    await tester.tap(find.text(AppStrings.trainingProgramNone));
    await tester.pumpAndSettle();
    expect(_sheetRows(tester), [
      '입질 없는 미용, 5회차',
      '산책 교육',
      AppStrings.trainingProgramNone,
      AppStrings.programCreateShort,
    ]);
    await tester.tap(find.text('산책 교육'));
    await tester.pumpAndSettle();

    expect(changes.last.programId, 32);
    expect(find.bySemanticsLabel('산책 교육, 3회차'), findsOneWidget);
  });

  testWidgets('만든 프로그램은 초안에 없어도 제목이 보인다', (tester) async {
    await _pump(
      tester,
      draft: _draft(),
      edit: const TrainingEdit(programId: 40),
      createdPrograms: const {40: '산책 교정'},
    );

    expect(find.text('산책 교정'), findsOneWidget);
    // 제목을 모를 때 쓰는 '프로그램'이 아니다 — 그 글자는 칸 이름표 하나뿐이다.
    expect(find.text(AppStrings.trainingProgramLabel), findsOneWidget);

    // 고르기 시트에도 그 줄이 있어 잇지 않음을 골랐다가 되돌릴 수 있다.
    await tester.tap(find.text('산책 교정'));
    await tester.pumpAndSettle();
    expect(_sheetRows(tester), [
      '산책 교정',
      AppStrings.trainingProgramNone,
      AppStrings.programView,
      AppStrings.programCreateShort,
    ]);
  });

  testWidgets('만들며 지난 기록을 이어 저장된 기록이 그 프로그램을 가리켜도 고르기 시트에 한 줄이다', (
    tester,
  ) async {
    // 초안이 아직 40 을 모른다 — 만든 제목과 저장된 기록의 제목이 둘 다 있다.
    final saved = RecordTraining.fromJson(
      trainingJson(programId: 40, programTitle: '산책 교정', sessionNo: 1),
    );
    await _pump(
      tester,
      draft: _draft(),
      saved: saved,
      edit: editOfSaved(saved),
      createdPrograms: const {40: '산책 교정'},
    );

    await tester.tap(find.bySemanticsLabel('산책 교정, 1회차'));
    await tester.pumpAndSettle();
    expect(_sheetRows(tester), [
      '산책 교정',
      AppStrings.trainingProgramNone,
      AppStrings.programView,
      AppStrings.programCreateShort,
    ]);
  });

  testWidgets('초안을 모르면 이어지지 않은 저장값이어도 줄이 프로그램 만들기가 아니고 곧바로 만들지 않는다', (
    tester,
  ) async {
    var created = 0;
    final saved = RecordTraining.fromJson(trainingJson(goal: '목줄'));
    await _pump(
      tester,
      saved: saved,
      edit: editOfSaved(saved),
      onCreateProgram: () => created++,
    );

    expect(find.text(AppStrings.programCreateShort), findsNothing);
    expect(find.text(AppStrings.trainingProgramNone), findsOneWidget);

    await tester.tap(find.text(AppStrings.trainingProgramNone));
    await tester.pumpAndSettle();
    expect(created, 0);
  });

  testWidgets('초안을 모를 때 줄을 누르면 받아 온 초안으로 정한다 — 고를 것이 있으면 고르기, 없으면 만들기, 못 받으면 아무것도', (
    tester,
  ) async {
    var created = 0;
    var loads = 0;
    TrainingDraft? loaded;
    final saved = RecordTraining.fromJson(trainingJson(goal: '목줄'));
    await _pump(
      tester,
      saved: saved,
      edit: editOfSaved(saved),
      onCreateProgram: () => created++,
      onLoadDraft: () async {
        loads++;
        return loaded;
      },
    );

    // 받지 못했다(실패는 기록 화면이 알린다) — 아무것도 열지 않는다.
    await tester.tap(find.text(AppStrings.trainingProgramNone));
    await tester.pumpAndSettle();
    expect(loads, 1);
    expect(created, 0);
    expect(find.byType(AppSheetAction), findsNothing);

    // 받은 초안에 진행 중 프로그램이 있다 — 고르기 시트.
    loaded = _draft(programs: [draftProgramJson()]);
    await tester.tap(find.text(AppStrings.trainingProgramNone));
    await tester.pumpAndSettle();
    expect(_sheetRows(tester), [
      '입질 없는 미용, 5회차',
      AppStrings.trainingProgramNone,
      AppStrings.programCreateShort,
    ]);
    expect(created, 0);
    await tester.tap(find.text(AppStrings.trainingProgramNone).last);
    await tester.pumpAndSettle();

    // 정말 없다 — 곧바로 만들기.
    loaded = _draft();
    await tester.tap(find.text(AppStrings.trainingProgramNone));
    await tester.pumpAndSettle();
    expect(loads, 3);
    expect(created, 1);
    expect(find.byType(AppSheetAction), findsNothing);
  });

  testWidgets('초안을 모르면 이어진 것·만든 것이 있어도 줄을 누를 때 먼저 초안을 받아 그것으로 고르기 시트를 연다', (
    tester,
  ) async {
    var loads = 0;
    TrainingDraft? loaded;
    final saved = RecordTraining.fromJson(
      trainingJson(programId: 31, programTitle: '입질 없는 미용', sessionNo: 4),
    );
    await _pump(
      tester,
      saved: saved,
      edit: editOfSaved(saved),
      createdPrograms: const {40: '산책 교정'},
      onLoadDraft: () async {
        loads++;
        return loaded;
      },
    );

    // 받지 못했다 — 낡은 줄들로 시트를 열지 않는다.
    await tester.tap(find.bySemanticsLabel('입질 없는 미용, 4회차'));
    await tester.pumpAndSettle();
    expect(loads, 1);
    expect(find.byType(AppSheetAction), findsNothing);

    loaded = _draft(
      programs: [
        draftProgramJson(),
        draftProgramJson(id: 32, title: '산책 교육', nextSessionNo: 2),
      ],
    );
    await tester.tap(find.bySemanticsLabel('입질 없는 미용, 4회차'));
    await tester.pumpAndSettle();
    expect(loads, 2);
    expect(_sheetRows(tester), [
      '입질 없는 미용, 5회차',
      '산책 교육, 2회차',
      '산책 교정',
      AppStrings.trainingProgramNone,
      AppStrings.programView,
      AppStrings.programCreateShort,
    ]);
  });

  testWidgets('진행 중 프로그램이 열둘이어도 고르기 시트를 굴려 마지막 줄을 고른다(폭 320·높이 640)', (
    tester,
  ) async {
    final changes = <TrainingEdit>[];
    await _pump(
      tester,
      width: 320,
      height: 640,
      draft: _draft(
        programs: [
          for (var i = 0; i < 12; i++)
            draftProgramJson(id: 100 + i, title: '프로그램 $i', nextSessionNo: 1),
        ],
      ),
      edit: const TrainingEdit(programId: 100),
      changes: changes,
    );

    await tester.ensureVisible(find.bySemanticsLabel('프로그램 0, 1회차'));
    await tester.tap(find.bySemanticsLabel('프로그램 0, 1회차'));
    await tester.pumpAndSettle();
    final last = find.bySemanticsLabel('프로그램 11, 1회차');
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();
    await tester.tap(last);
    await tester.pumpAndSettle();

    expect(changes.last.programId, 111);
    expect(find.byType(AppSheetAction), findsNothing);
  });

  testWidgets('프로그램 줄을 눌러 잇지 않음을 고른다', (tester) async {
    final changes = <TrainingEdit>[];
    await _pump(
      tester,
      draft: _draft(programs: [draftProgramJson()], programId: 31),
      edit: const TrainingEdit(programId: 31),
      changes: changes,
    );

    await tester.tap(find.bySemanticsLabel('입질 없는 미용, 5회차'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.trainingProgramNone));
    await tester.pumpAndSettle();

    expect(changes.last.programId, isNull);
    expect(find.text(AppStrings.trainingProgramNone), findsOneWidget);
  });

  testWidgets('저장된 회차와 초안의 회차를 가려 보인다', (tester) async {
    final saved = RecordTraining.fromJson(
      trainingJson(programId: 31, programTitle: '입질 없는 미용', sessionNo: 4),
    );
    await _pump(
      tester,
      draft: _draft(
        programs: [
          draftProgramJson(),
          draftProgramJson(id: 32, title: '산책 교육', nextSessionNo: 2),
        ],
      ),
      saved: saved,
      edit: editOfSaved(saved),
    );
    expect(find.bySemanticsLabel('입질 없는 미용, 4회차'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('입질 없는 미용, 4회차'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('산책 교육, 2회차'));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('산책 교육, 2회차'), findsOneWidget);
    expect(find.bySemanticsLabel('입질 없는 미용, 4회차'), findsNothing);
  });

  testWidgets('지난 회차에 고른 항목이 앞에 온다', (tester) async {
    await _pump(tester, draft: _draft(activityIds: [3]));

    final play = tester.getTopLeft(_chip('놀이'));
    final mat = tester.getTopLeft(_chip('매트'));
    expect(play.dy < mat.dy || (play.dy == mat.dy && play.dx < mat.dx), true);
  });

  testWidgets('끈 항목도 이 기록에 골라져 있으면 보인다', (tester) async {
    await _pump(
      tester,
      form: _formWith(
        activities: [_opt(1, '매트', 1, hidden: true), _opt(2, '욕조', 2, hidden: true)],
      ),
      edit: const TrainingEdit(activityIds: [2]),
    );

    expect(_chip('욕조'), findsOneWidget);
    expect(_chip('매트'), findsNothing);
  });

  testWidgets('더하기를 누르면 어느 목록인지 알린다', (tester) async {
    final added = <TrainingList>[];
    await _pump(tester, added: added);

    await tester.tap(find.byKey(const ValueKey('add-situation')));
    await tester.tap(find.byKey(const ValueKey('add-activity')));

    expect(added, [TrainingList.situation, TrainingList.activity]);
  });

  testWidgets('더하기 칩은 곁의 선택 칩과 높이가 같고 폭이 44 이상이다', (tester) async {
    await _pump(tester);

    for (final key in ['add-activity', 'add-situation']) {
      final add = tester.getSize(find.byKey(ValueKey(key)));
      final chip = tester.getSize(_chip('매트'));
      expect(add.height, chip.height, reason: key);
      expect(add.width, greaterThanOrEqualTo(44), reason: key);
    }
  });

  testWidgets('스무 개를 채우면 고르지 않은 칩은 눌리지 않는다', (tester) async {
    final changes = <TrainingEdit>[];
    await _pump(
      tester,
      form: _formWith(
        activities: [for (var i = 1; i <= 21; i++) _opt(i, '항목$i', i)],
      ),
      edit: TrainingEdit(activityIds: [for (var i = 1; i <= 20; i++) i]),
      changes: changes,
    );

    await tester.tap(_chip('항목21'), warnIfMissed: false);
    await tester.pump();
    expect(changes, isEmpty);

    await tester.tap(_chip('항목20'));
    await tester.pump();
    expect(changes.single.activityIds.length, 19);
  });

  testWidgets('멈춤을 켜면 알린다', (tester) async {
    final changes = <TrainingEdit>[];
    await _pump(tester, changes: changes);

    expect(find.text(AppStrings.trainingStoppedText), findsOneWidget);
    await tester.tap(find.byType(AppSwitch));
    await tester.pump();

    expect(changes.last.stopped, true);
  });

  testWidgets('빼기를 누르면 알린다', (tester) async {
    var removed = 0;
    await _pump(tester, onRemove: () => removed++);

    await tester.tap(find.text(AppStrings.trainingRemove));

    expect(removed, 1);
  });

  testWidgets('저장 중에는 눌리지 않는다', (tester) async {
    await _pump(
      tester,
      enabled: false,
      draft: _draft(programs: [draftProgramJson()], programId: 31),
      edit: const TrainingEdit(programId: 31).toggleSituation(11),
    );

    await tester.tap(_chip('매트'));
    await tester.tap(_level('11', 2));
    await tester.tap(_level('tension', 2));
    await tester.tap(find.byType(AppSwitch));
    await tester.tap(find.bySemanticsLabel('입질 없는 미용, 5회차'));
    await tester.tap(find.byKey(const ValueKey('add-activity')));
    await tester.pumpAndSettle();

    expect(_chipPicked(tester, '매트'), false);
    expect(_picked(tester, _level('11', 2)), false);
    expect(_picked(tester, _level('tension', 2)), false);
    expect(find.text(AppStrings.trainingProgramNone), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).enabled,
      false,
    );
  });

  testWidgets('폭 320 에서 30자 이름의 항목과 여섯 칸이 넘치지 않는다', (tester) async {
    final long = '가' * 30;
    await _pump(
      tester,
      width: 320,
      form: _formWith(
        activities: [_opt(1, long, 1), _opt(2, '매트', 2)],
        situations: [_opt(11, long, 1)],
        fields: _fieldsWith('tension', label: '나' * 30),
      ),
      edit: TrainingEdit(
        activityIds: const [1],
      ).toggleSituation(11).withLevel(11, 5),
    );

    expect(tester.takeException(), isNull);
    for (final who in ['11', 'tension']) {
      for (var i = 0; i < 6; i++) {
        expect(tester.getSize(_level(who, i)).height, greaterThanOrEqualTo(44));
      }
      expect(
        tester.getSize(_level(who, 0)).width,
        tester.getSize(_level(who, 5)).width,
      );
    }
  });

  testWidgets('닫힌 한 줄 — 프로그램 줄이 붙고, 일하는 중이면 눌리지 않는다', (tester) async {
    var taps = 0;
    Future<void> show({required bool busy, String? line}) => tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: Scaffold(
          body: TrainingClosedRow(
            programLine: line,
            busy: busy,
            onTap: () => taps++,
          ),
        ),
      ),
    );

    await show(busy: false);
    await tester.tap(find.text(AppStrings.trainingAdd));
    expect(taps, 1);

    await show(busy: true, line: '입질 없는 미용 5회차');
    // 단추에는 하는 일만, 이어질 프로그램은 그 아래에 작게 — 화면 읽기는 둘을 이어 읽는다.
    expect(find.bySemanticsLabel(AppStrings.trainingAddFor('입질 없는 미용 5회차')), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('입질 없는 미용 5회차')).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(find.text(AppStrings.trainingAdd)).dy),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(TrainingClosedRow));
    expect(taps, 1);
  });

  group('누가 보는지 이름표에 적는다', () {
    Finder mark(String text) => find.textContaining(text);

    testWidgets('알림장에 실리는 칸에는 그렇게 적혀 있다', (tester) async {
      await _pump(
        tester,
        form: _formWith(fields: _fieldsWith('goal', reportVisible: true)),
      );

      expect(mark(AppStrings.trainingGoesToReport), findsOneWidget);
      final label = _top(tester, find.text(AppStrings.trainingGoalLabel));
      expect(
        _top(tester, mark(AppStrings.trainingGoesToReport)),
        closeTo(label, 6),
        reason: '이름표와 같은 줄',
      );
    });

    testWidgets('내부 글 칸에는 매장만 본다고 적혀 있다', (tester) async {
      await _pump(tester);

      expect(mark(AppStrings.trainingShopOnly), findsNWidgets(2));
      final note = _top(tester, find.text(AppStrings.trainingNoteLabel));
      final plan = _top(tester, find.text(AppStrings.trainingNextPlanLabel));
      expect(_top(tester, mark(AppStrings.trainingShopOnly).at(0)), closeTo(note, 6));
      expect(_top(tester, mark(AppStrings.trainingShopOnly).at(1)), closeTo(plan, 6));
    });

    testWidgets('싣지 않는 칸에는 아무 표시가 없다', (tester) async {
      await _pump(tester);

      expect(mark(AppStrings.trainingGoesToReport), findsNothing);
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text(AppStrings.trainingTensionLabel),
            matching: find.byType(Row),
          ).first,
          matching: find.byType(Text),
        ),
        findsOneWidget,
      );
    });

    testWidgets('폭 320 에서 30자 이름과 표시가 넘치지 않는다', (tester) async {
      await _pump(
        tester,
        width: 320,
        form: _formWith(
          fields: _fieldsWith(
            'goal',
            label: '가' * 30,
            reportVisible: true,
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(mark(AppStrings.trainingGoesToReport), findsOneWidget);
      expect(
        tester.getTopRight(mark(AppStrings.trainingGoesToReport)).dx,
        lessThanOrEqualTo(320),
      );
    });

    testWidgets('매장 칸에도 알림장에 싣는 칸에만 표시가 붙는다', (tester) async {
      _view(tester);
      final fields = [
        for (final j in [
          recordFieldJson(id: 7, label: '털 길이', kind: 'text', reportVisible: true),
          recordFieldJson(id: 8, label: '특이 사항', kind: 'text', position: 2),
        ])
          ?RecordField.tryParse(j),
      ];
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            body: RecordFieldInputs(
              fields: fields,
              controllers: {
                7: TextEditingController(),
                8: TextEditingController(),
              },
              checked: const {},
              onChecked: (_, _) {},
              badNumbers: const {},
              enabled: true,
            ),
          ),
        ),
      );

      expect(mark(AppStrings.trainingGoesToReport), findsOneWidget);
    });
  });

  group('매장 칸', () {
    Future<void> pumpFields(
      WidgetTester tester, {
      required List<RecordField> fields,
      Map<int, TextEditingController> controllers = const {},
      Set<int> checked = const {},
      Set<int> bad = const {},
      List<(int, bool)>? toggled,
      bool enabled = true,
    }) async {
      _view(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: RecordFieldInputs(
                fields: fields,
                controllers: controllers,
                checked: checked,
                onChecked: (id, on) => toggled?.add((id, on)),
                badNumbers: bad,
                enabled: enabled,
              ),
            ),
          ),
        ),
      );
    }

    List<RecordField> three() => [
      for (final j in [
        recordFieldJson(id: 7, label: '털 길이', kind: 'number', unit: 'mm'),
        recordFieldJson(id: 8, label: '특이 사항', kind: 'text', position: 2),
        recordFieldJson(id: 9, label: '빗질함', kind: 'check', position: 3),
      ])
        ?RecordField.tryParse(j),
    ];

    testWidgets('매장 칸 — 글·수·체크가 종류대로 그려지고 단위가 붙는다', (tester) async {
      final toggled = <(int, bool)>[];
      final controllers = {
        7: TextEditingController(),
        8: TextEditingController(),
      };
      await pumpFields(
        tester,
        fields: three(),
        controllers: controllers,
        toggled: toggled,
      );

      expect(find.text('털 길이'), findsOneWidget);
      expect(find.text('mm'), findsOneWidget);
      expect(find.text('특이 사항'), findsOneWidget);
      expect(find.text('빗질함'), findsOneWidget);
      final number = tester.widget<TextField>(find.byKey(const ValueKey('field-7')));
      expect(number.keyboardType, const TextInputType.numberWithOptions(decimal: true));
      final text = tester.widget<TextField>(find.byKey(const ValueKey('field-8')));
      expect(text.maxLines, 1);

      await tester.enterText(find.byKey(const ValueKey('field-8')), '귀 안쪽');
      expect(controllers[8]!.text, '귀 안쪽');

      await tester.tap(find.byKey(const ValueKey('field-9')));
      expect(toggled, [(9, true)]);
    });

    testWidgets('매장 칸 — 틀린 수 아래에 문구가 보인다', (tester) async {
      await pumpFields(
        tester,
        fields: three(),
        controllers: {7: TextEditingController(text: '1.23')},
        bad: {7},
      );

      expect(find.text(AppStrings.fieldNumberInvalid), findsOneWidget);
    });
  });
}
