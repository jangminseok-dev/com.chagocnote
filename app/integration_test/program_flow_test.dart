// ⑰-3b 완료 기준 — 실제 백엔드에 붙은 앱을 시뮬레이터에서 조작해 교육 프로그램을 반려동물 상세에서 만들고(지난 기록 잇기),
// 기록 화면에서 회차로 잇고, 프로그램 화면의 처음 → 지금·회차를 보고, 고치고, 끝내고 다시 열고, 기록 화면에서 새로 만들고,
// 기록 찾기에서 프로그램 글로 그 아이의 [기록] 탭에 가고, 사장만 지우는지 센다. 결과는 API 로 다시 읽어 견준다.
// 프로그램 글·교육 글은 출력하지 않는다(같다/들었다/수만) — 글자로 찾는 것도 설명에 글이 실리지 않는 술어로 찾는다.
// 도구는 `flow_kit.dart`.
//
// 준비(infra/ 에서): bash ../app/tool/prepare_program_flow.sh → 마지막 줄의 --dart-define 들(실행마다 새로).
//   에뮬레이터는 `adb reverse tcp:8080 tcp:8080`.
// 실행(app/ 에서):
//   SHOTS_DIR=... flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/program_flow_test.dart -d <기기> \
//     --dart-define=APP_ENV=dev --dart-define=API_BASE_URL=http://127.0.0.1:8080 <준비의 --dart-define 들>
//
// 직원 단계(8)는 같은 흐름 안에서 로그아웃하고 직원으로 다시 로그인해 화면에서 본다(④-2a 흐름과 같다).

import 'package:chagocnote/app.dart';
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/design/bridge/glass_setup.dart';
import 'package:chagocnote/design/widgets/app_choice_chip.dart';
import 'package:chagocnote/design/widgets/app_error_banner.dart';
import 'package:chagocnote/design/widgets/app_error_retry.dart';
import 'package:chagocnote/design/widgets/app_segment.dart';
import 'package:chagocnote/design/widgets/app_sheet_action.dart';
import 'package:chagocnote/design/widgets/app_switch.dart';
import 'package:chagocnote/design/widgets/pressable.dart';
import 'package:chagocnote/features/customer/screens/pet_detail_screen.dart';
import 'package:chagocnote/features/search/api/search_models.dart';
import 'package:chagocnote/features/search/state/search_controller.dart';
import 'package:chagocnote/features/visit/api/program_models.dart';
import 'package:chagocnote/features/visit/api/record_models.dart';
import 'package:chagocnote/features/visit/screens/program_edit_screen.dart';
import 'package:chagocnote/features/visit/screens/program_screen.dart';
import 'package:chagocnote/features/visit/screens/record_training_section.dart';
import 'package:chagocnote/features/visit/state/visit_providers.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'flow_kit.dart';

const shopId = int.fromEnvironment('SHOP');
const petId = int.fromEnvironment('PET');
const bathId = int.fromEnvironment('BATH');
const actId = int.fromEnvironment('ACT');
const visitA = int.fromEnvironment('VISIT_A');
const visitB = int.fromEnvironment('VISIT_B');
const visitC = int.fromEnvironment('VISIT_C');
const ownerName = String.fromEnvironment('OWNER');
const staffName = String.fromEnvironment('STAFF');

// 지어낸 글이다 — 단계 이름과 실패 문구에는 적지 않는다.
const firstName = '낯선 손길 익히기';
const secondName = '산책 줄 연습';
const goalWord = '차분히';
const goalText = '드라이어 앞에서 $goalWord 기다리기';
const endNote = '목표를 이뤘어요';

/// 글이 꼭 같은 Text — `find.text` 와 달리 찾지 못해도 설명에 글이 실리지 않는다.
Finder textIs(String s) =>
    find.byWidgetPredicate((w) => w is Text && w.data == s);
Finder textEnds(String s) =>
    find.byWidgetPredicate((w) => w is Text && (w.data ?? '').endsWith(s));
Finder textStarts(String s) =>
    find.byWidgetPredicate((w) => w is Text && (w.data ?? '').startsWith(s));
Finder pressStarts(String s) => find.byWidgetPredicate(
  (w) => w is Pressable && (w.semanticLabel ?? '').startsWith(s),
);
Finder chip(String label) =>
    find.byWidgetPredicate((w) => w is AppChoiceChip && w.label == label);
Finder sheetAction(String label) =>
    find.byWidgetPredicate((w) => w is AppSheetAction && w.label == label);

/// 기록 화면의 교육 부분 안 — 메뉴 칩(목욕)과 시트의 같은 이름 줄을 피한다.
Finder inTraining(Finder f) =>
    find.descendant(of: find.byType(RecordTrainingSection), matching: f);

/// 프로그램 화면의 회차 줄 — 이름표가 `N회차, M월 D일` 로 시작한다.
Finder sessionRow(int n) => find.descendant(
  of: find.byType(ProgramScreen),
  matching: pressStarts('${AppStrings.trainingSession(n)}, '),
);
final _anySession = RegExp(r'^\d+회차, ');
int sessionRowCount() => find
    .descendant(
      of: find.byType(ProgramScreen),
      matching: find.byWidgetPredicate(
        (w) => w is Pressable && _anySession.hasMatch(w.semanticLabel ?? ''),
      ),
    )
    .evaluate()
    .length;

Future<RecordTraining?> trainingOf(int visitId) async =>
    (await container.read(visitApiProvider).detail(shopId, visitId))
        .record
        ?.training;
Future<ProgramList> programsOf() =>
    container.read(visitApiProvider).petPrograms(shopId, petId);
Future<TrainingProgram> programOf(int id) =>
    container.read(visitApiProvider).program(shopId, id);

/// 기록 화면을 연다 — 방문 상세를 거치지 않고 길로 간다.
Future<void> openRecord(int visitId) async {
  router.go('/home');
  await pumpFor(const Duration(milliseconds: 300));
  router.push('/visits/$visitId/record');
  await waitFor(find.byKey(ScreenKeys.visitRecord));
  await pumpFor(const Duration(seconds: 1));
}

/// 반려동물 상세를 [기록] 탭으로 연다(기록 찾기에서 오는 길과 같다).
Future<void> openPetRecords() async {
  router.go('/home');
  await pumpFor(const Duration(milliseconds: 300));
  router.push('/pets/$petId?tab=records');
  await waitFor(find.byKey(ScreenKeys.petDetail));
  await pumpFor(const Duration(seconds: 1));
}

Future<void> openProgram(int id) async {
  router.go('/home');
  await pumpFor(const Duration(milliseconds: 300));
  router.push('/training-programs/$id');
  await waitFor(find.byType(ProgramScreen));
  await pumpFor(const Duration(seconds: 1));
}

/// [저장]을 누르고 기록 화면이 닫힐 때까지 기다린다.
Future<void> saveAndClose() async {
  await tap(btn(AppStrings.save));
  await gone(find.byKey(ScreenKeys.visitRecord), '저장한 뒤에도 기록 화면이 닫히지 않았다');
}

Future<void> gone(Finder f, String what) async {
  final end = DateTime.now().add(const Duration(seconds: 20));
  while (f.evaluate().isNotEmpty) {
    if (DateTime.now().isAfter(end)) throw TestFailure(what);
    await pumpFor(const Duration(milliseconds: 200));
  }
  await pumpFor(const Duration(milliseconds: 500));
}

/// 프로그램 화면의 `···` 시트를 연다.
Future<void> openMore() async {
  await tap(p(AppStrings.more));
  await waitFor(sheetAction(AppStrings.programEdit));
}

void main() {
  binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('⑰-3b 완료 기준', timeout: const Timeout(Duration(minutes: 20)), (
    tester,
  ) async {
    t = tester;
    await initializeGlass();
    await t.pumpWidget(buildRoot());
    final end = DateTime.now().add(const Duration(seconds: 40));
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 100));
      drain();
      if (find.byKey(ScreenKeys.login).evaluate().isNotEmpty ||
          find.byKey(ScreenKeys.home).evaluate().isNotEmpty ||
          find.byKey(ScreenKeys.shopSelect).evaluate().isNotEmpty) {
        break;
      }
    }
    if (find.byKey(ScreenKeys.login).evaluate().isEmpty) await logout();
    await login(ownerName);

    final form = await container.read(visitApiProvider).trainingForm(shopId);
    final bathLabel = form.situations.firstWhere((o) => o.id == bathId).label;
    final actLabel = form.activities.firstWhere((o) => o.id == actId).label;
    var first = 0;
    var second = 0;

    await step('1', '반려동물 상세 [기록] — 만들기 한 줄 → 시트(지난 기록 1개 잇기, 켜짐) → 만들기 → 프로그램 화면 1회차', () async {
      router.go('/home');
      await pumpFor(const Duration(milliseconds: 300));
      router.push('/pets/$petId');
      await waitFor(find.byKey(ScreenKeys.petDetail));
      await tap(find.text(AppStrings.petTabRecords));
      final create = find.byKey(const ValueKey('program-row-create'));
      await waitFor(create);
      final rows = find.byWidgetPredicate((w) {
        final k = w.key;
        return k is ValueKey<String> && k.value.startsWith('program-row-');
      });
      soft(rows.evaluate().length == 1, '프로그램 줄이 만들기 한 줄이 아니다');
      soft(
        t.getTopLeft(create).dy <
            t.getTopLeft(find.text(AppStrings.petRecordsSearch)).dy,
        '만들기 줄이 기록 찾기 줄 위에 있지 않다',
      );
      await shot('01a-pet-records');
      await tap(create);
      final attach = find.byWidgetPredicate(
        (w) => w is AppSwitch && w.semanticLabel == AppStrings.programAttachPast(1),
      );
      await waitFor(attach);
      soft(t.widget<AppSwitch>(attach).value, '지난 기록 잇기 스위치가 꺼져 있다');
      await enter('program-create-name', firstName);
      await shot('01b-create-sheet');
      await tap(btn(AppStrings.programCreateSubmit));
      await waitFor(find.byType(ProgramScreen));
      await waitFor(sessionRow(1));
      first = int.parse(router.state.uri.path.split('/').last);
      soft(textIs(firstName).evaluate().isNotEmpty, '프로그램 화면의 제목이 적은 이름과 다르다');
      soft(sessionRowCount() == 1, '회차 줄이 하나가 아니다');
      await shot('01c-program');
      final a = await trainingOf(visitA);
      soft(a?.programId == first && a?.sessionNo == 1, '방문 A 가 새 프로그램의 1회차로 이어지지 않았다');
      soft((await programsOf()).unlinkedCount == 0, '잇지 않은 교육 기록이 남았다');
    });

    await step('2', 'B — 닫힌 줄에 2회차 → 열어 상황 하나에 수 → [저장] → 2회차', () async {
      await openRecord(visitB);
      final closed = p(
        AppStrings.trainingAddFor('$firstName ${AppStrings.trainingSession(2)}'),
      );
      await waitFor(closed);
      await shot('02a-closed-row');
      await tap(closed);
      await waitFor(find.byKey(const ValueKey('training-goal')));
      await tap(inTraining(chip(bathLabel)));
      await tap(find.byKey(const ValueKey('level-$bathId-2')));
      await shot('02b-filled');
      await saveAndClose();
      final b = await trainingOf(visitB);
      soft(b?.programId == first && b?.sessionNo == 2, '방문 B 가 2회차로 이어지지 않았다');
      soft(
        b != null &&
            b.reactions.length == 1 &&
            b.reactions.first.optionId == bathId &&
            b.reactions.first.level == 2,
        '상황의 수가 기록에 없다',
      );
    });

    await step('3', '프로그램 화면 — 처음 → 지금 4 → 2, 회차 둘(2회차가 위), 2회차 → 방문 B 상세', () async {
      await openPetRecords();
      final row = find.byKey(ValueKey('program-row-$first'));
      await waitFor(row);
      soft(
        p('$firstName, ${AppStrings.trainingSession(2)}').evaluate().isNotEmpty,
        '반려동물 상세의 줄이 이름과 2회차가 아니다',
      );
      await tap(row);
      await waitFor(find.byType(ProgramScreen));
      await waitFor(find.text('처음 4, 지금 2'));
      final progressRow = find.ancestor(of: find.text('처음 4, 지금 2'), matching: find.byType(Row)).first;
      soft(
        find.descendant(of: progressRow, matching: textIs(bathLabel)).evaluate().isNotEmpty,
        '처음 4, 지금 2 가 목욕의 줄이 아니다',
      );
      soft(sessionRowCount() == 2, '회차 줄이 둘이 아니다');
      await reveal(sessionRow(1));
      soft(
        t.getTopLeft(sessionRow(2)).dy < t.getTopLeft(sessionRow(1)).dy,
        '2회차가 1회차 위에 있지 않다',
      );
      await shot('03a-program');
      await tap(sessionRow(2));
      await waitFor(find.byKey(ScreenKeys.visitDetail));
      soft(router.state.uri.path == '/visits/$visitB', '2회차 줄이 방문 B 로 가지 않았다');
      await shot('03b-visit-b');
    });

    await step('4', '[고치기] — 목표와 처음 긴장 정도 5 → [저장] → 처음 → 지금 5 → 2', () async {
      await openProgram(first);
      await openMore();
      soft(sheetAction(AppStrings.programDelete).evaluate().isNotEmpty, '사장의 ··· 에 지우기가 없다');
      await tap(sheetAction(AppStrings.programEdit));
      await waitFor(find.byType(ProgramEditScreen));
      await waitFor(find.byKey(const ValueKey('program-goal')));
      await enter('program-goal', goalText);
      await tap(find.descendant(of: find.byType(ProgramEditScreen), matching: chip(bathLabel)));
      await tap(find.byKey(const ValueKey('level-$bathId-5')));
      await shot('04a-edit');
      await tap(btn(AppStrings.save));
      await gone(find.byType(ProgramEditScreen), '저장한 뒤에도 고치기 화면이 닫히지 않았다');
      await waitFor(find.text('처음 5, 지금 2'));
      soft(find.text('처음 4, 지금 2').evaluate().isEmpty, '옛 처음과 지금이 남아 있다');
      soft(textIs(goalText).evaluate().isNotEmpty, '프로그램 화면의 목표가 적은 글과 다르다');
      await shot('04b-program');
      final program = await programOf(first);
      soft(program.goal == goalText, '목표가 서버에 같게 남지 않았다');
      soft(
        program.baseline.length == 1 &&
            program.baseline.single.optionId == bathId &&
            program.baseline.single.level == 5,
        '처음 긴장 정도가 서버에 없다',
      );
      soft(program.name == firstName, '고치지 않은 이름이 바뀌었다');
    });

    await step('5', '[끝내기] → 끝남 → B 의 시트에서 연결 안 함 → 끝낸 줄로 되돌려 [저장] → 그대로 → [다시 열기]', () async {
      await openProgram(first);
      await tap(btn(AppStrings.programEnd));
      await waitFor(find.byKey(const ValueKey('program-end-note')));
      await enter('program-end-note', endNote);
      await shot('05a-end-sheet');
      await tap(btn(AppStrings.programEnd).last);
      await waitFor(textEnds('일 끝남'));
      soft(btn(AppStrings.programReopen).evaluate().isNotEmpty, '다시 열기 버튼이 없다');
      await shot('05b-ended');
      final ended = await programOf(first);
      soft(!ended.active && ended.endedOn != null, '서버에서 끝나지 않았다');
      soft(ended.endNote == endNote, '끝낸 까닭이 서버에 같게 남지 않았다');
      soft(ended.goal == goalText, '끝내기가 목표를 바꿨다');

      await openRecord(visitB);
      await waitFor(find.byKey(const ValueKey('training-goal')));
      final linked = inTraining(p('$firstName, ${AppStrings.trainingSession(2)}'));
      await waitFor(linked);
      await tap(linked);
      await waitFor(sheetAction(AppStrings.trainingProgramNone));
      soft(sheetAction(firstName).evaluate().isNotEmpty, '시트에 끝낸 프로그램 줄이 없다');
      await shot('05c-pick-sheet');
      await tap(sheetAction(AppStrings.trainingProgramNone));
      final none = inTraining(p(AppStrings.trainingProgramNone));
      await waitFor(none);
      await tap(none);
      await waitFor(sheetAction(firstName));
      await shot('05d-ended-row-kept');
      await tap(sheetAction(firstName));
      await waitFor(linked);
      await saveAndClose();
      final b = await trainingOf(visitB);
      soft(b?.programId == first && b?.sessionNo == 2, '되돌린 이음이 그대로가 아니다');

      await openPetRecords();
      final endedRow = find.byKey(const ValueKey('program-row-ended'));
      await waitFor(endedRow);
      soft(find.text(AppStrings.programEndedCount(1)).evaluate().isNotEmpty, '끝난 프로그램 1개 줄이 없다');
      await tap(endedRow);
      final pick = find.byWidgetPredicate(
        (w) => w is AppSheetAction && w.label == firstName && w.note == AppStrings.trainingSession(2),
      );
      await waitFor(pick);
      await tap(pick);
      await waitFor(find.byType(ProgramScreen));
      await tap(btn(AppStrings.programReopen));
      await waitFor(textStarts('${AppStrings.programActive}, '));
      soft(btn(AppStrings.programEnd).evaluate().isNotEmpty, '끝내기 버튼이 돌아오지 않았다');
      await shot('05e-reopened');
      final reopened = await programOf(first);
      soft(reopened.active && reopened.endedOn == null, '서버에서 다시 열리지 않았다');
    });

    await step('6', 'C — [교육 기록 추가] → 프로그램 시트 → 프로그램 만들기 → 그 이름 → 한 것 하나 → [저장] → 새 프로그램 1회차', () async {
      await openRecord(visitC);
      final closed = p(
        AppStrings.trainingAddFor('$firstName ${AppStrings.trainingSession(3)}'),
      );
      await waitFor(closed);
      await tap(closed);
      await waitFor(find.byKey(const ValueKey('training-goal')));
      final line = inTraining(p('$firstName, ${AppStrings.trainingSession(3)}'));
      await waitFor(line);
      await tap(line);
      await waitFor(sheetAction(AppStrings.programCreateShort));
      soft(sheetAction(AppStrings.programView).evaluate().isNotEmpty, '이어져 있는데 프로그램 보기 줄이 없다');
      await shot('06a-pick-sheet');
      await tap(sheetAction(AppStrings.programCreateShort));
      await waitFor(find.byKey(const ValueKey('program-create-name')));
      await pumpFor(const Duration(seconds: 1));
      soft(
        find.textContaining('지난 교육 기록').evaluate().isEmpty,
        '잇지 않은 기록이 없는데 잇기 스위치가 보인다',
      );
      await enter('program-create-name', secondName);
      await shot('06b-create-sheet');
      await tap(btn(AppStrings.programCreateSubmit));
      await gone(find.byKey(const ValueKey('program-create-name')), '만든 뒤에도 만들기 시트가 닫히지 않았다');
      await waitFor(inTraining(pressStarts(secondName)));
      soft(find.byKey(ScreenKeys.visitRecord).evaluate().isNotEmpty, '만든 뒤 기록 화면에 머물지 않았다');
      await tap(inTraining(chip(actLabel)));
      await shot('06c-created');
      await saveAndClose();
      final list = await programsOf();
      final made = list.programs.where((p) => p.title == secondName).toList();
      soft(made.length == 1, '새 프로그램이 목록에 하나가 아니다');
      if (made.isNotEmpty) second = made.single.id;
      final c = await trainingOf(visitC);
      soft(second != 0 && c?.programId == second && c?.sessionNo == 1, '방문 C 가 새 프로그램의 1회차로 이어지지 않았다');
      soft(c != null && c.activities.any((a) => a.id == actId), '고른 한 것이 기록에 없다');
    });

    await step('7', '기록 찾기 — 목표의 낱말 → 교육 프로그램 줄 → 그 아이의 [기록] 탭(프로그램 줄)', () async {
      // 색인기를 기다린다(30초까지) — 프로그램 글이 그 낱말로 찾아질 때까지.
      final search = container.read(searchApiProvider);
      final end = DateTime.now().add(const Duration(seconds: 30));
      var ready = false;
      while (!ready && DateTime.now().isBefore(end)) {
        final result = await search.search(shopId, goalWord);
        ready = result.items.any(
          (i) => i.kind == SearchKind.programNote && i.openPetId == petId,
        );
        if (!ready) await pumpFor(const Duration(milliseconds: 500));
      }
      soft(ready, '30초 안에 프로그램 글이 검색되지 않았다');
      router.go('/home');
      await pumpFor(const Duration(milliseconds: 300));
      router.push('/search');
      await waitFor(find.byKey(ScreenKeys.search));
      await enter('search-field', goalWord);
      await pumpFor(const Duration(milliseconds: 900));
      final row = find.byElementPredicate((element) {
        final key = element.widget.key;
        if (key is! ValueKey<String> || !key.value.startsWith('search-item-')) return false;
        var hit = false;
        void visit(Element child) {
          final w = child.widget;
          if (w is Text && (w.data ?? '').startsWith(AppStrings.searchKindProgramNote)) hit = true;
          child.visitChildren(visit);
        }

        element.visitChildren(visit);
        return hit;
      });
      await waitFor(row);
      soft(find.textContaining('AI').evaluate().isEmpty, '화면에 AI 라는 말이 있다');
      await shot('07a-search');
      await tap(row);
      await waitFor(find.byKey(ScreenKeys.petDetail));
      await pumpFor(const Duration(seconds: 1));
      soft(router.state.uri.path == '/pets/$petId', '다른 아이로 갔다');
      soft(
        t.widget<AppSegment>(find.byType(AppSegment)).currentIndex == PetDetailScreen.recordsTab,
        '[기록] 탭이 아니다',
      );
      soft(find.byKey(ValueKey('program-row-$first')).evaluate().isNotEmpty, '[기록] 탭에 프로그램 줄이 없다');
      await shot('07b-pet-records');
    });

    await step('8', '직원의 ··· 에는 지우기가 없다 → 사장이 지우면 화면이 닫히고 C 의 이음이 풀린다', () async {
      await logout();
      await login(staffName);
      await openProgram(second);
      await openMore();
      soft(sheetAction(AppStrings.programDelete).evaluate().isEmpty, '직원의 ··· 에 지우기가 있다');
      await shot('08a-staff-more');
      // 시트 밖(화면 위쪽)을 눌러 내린다.
      await t.tapAt(const Offset(20, 80));
      await pumpFor(const Duration(milliseconds: 800));
      soft(sheetAction(AppStrings.programEdit).evaluate().isEmpty, '직원의 ··· 시트가 닫히지 않았다');
      await logout();
      await login(ownerName);
      await openProgram(second);
      await openMore();
      await tap(sheetAction(AppStrings.programDelete));
      await waitFor(btn(AppStrings.programDelete));
      soft(find.text(AppStrings.programDeleteAsk).evaluate().isNotEmpty, '묻는 글이 없다');
      await shot('08b-delete-ask');
      // 닫힐 때까지 화면을 프레임마다 본다 — 지운 프로그램을 다시 읽은 오류(띠·전면)가 보이면 안 된다.
      // 한계: 지금의 go_router 길은 전환이 없어 화면이 누른 뒤 첫 프레임에 빠진다(iOS 시뮬레이터에서 남은
      // 프레임 1). 그래서 이 반복은 닫히는 동안을 거의 보지 못한다 — 닫히는 동안의 띠는 위젯 테스트
      // (program_screen_test.dart 의 '지운 뒤 닫히는 동안 …', 전환이 있는 길)가 확인한다. 남은 프레임 수만 적어 둔다.
      await t.tap(btn(AppStrings.programDelete).first);
      var sawError = false;
      var frames = 0;
      final end = DateTime.now().add(const Duration(seconds: 20));
      while (find.byType(ProgramScreen).evaluate().isNotEmpty) {
        if (DateTime.now().isAfter(end)) throw TestFailure('지운 뒤에도 프로그램 화면이 닫히지 않았다');
        await t.pump(const Duration(milliseconds: 16));
        drain();
        frames++;
        final inScreen = [
          find.descendant(of: find.byType(ProgramScreen), matching: find.byType(AppErrorBanner)),
          find.descendant(of: find.byType(ProgramScreen), matching: find.byType(AppErrorRetry)),
        ];
        if (inScreen.any((f) => f.evaluate().isNotEmpty)) {
          if (!sawError) await shot('08c-error-while-closing');
          sawError = true;
        }
      }
      note('지운 뒤 프로그램 화면이 남아 있던 프레임 $frames');
      soft(!sawError, '지운 뒤 닫히는 동안 오류가 보였다');
      await pumpFor(const Duration(milliseconds: 500));
      await shot('08d-closed');
      final c = await trainingOf(visitC);
      soft(c != null && c.programId == null, '방문 C 의 이음이 풀리지 않았다');
      soft(c?.activities.any((a) => a.id == actId) ?? false, '방문 C 의 교육 부분이 남지 않았다');
      final list = await programsOf();
      soft(list.programs.every((p) => p.id != second), '지운 프로그램이 목록에 남았다');
      soft(list.programs.any((p) => p.id == first), '다른 프로그램까지 사라졌다');
    });

    debugPrint('===== 결과 =====');
    for (final r in results) {
      debugPrint(r);
    }
    expect(results.where((r) => r.startsWith('FAIL')), isEmpty);
  });
}
