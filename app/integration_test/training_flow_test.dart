// ⑰-3a 완료 기준 — 실제 백엔드에 붙은 앱을 시뮬레이터에서 조작해 기록 화면의 교육 부분이 설계의 합격선을 넘는지 센다:
// 가장 짧은 교육 기록은 누르기 세 번, 지난 회차의 `다음에 할 것` 이 `오늘의 목표` 에 채워진다, 지난 회차에 고른 항목이
// 앞에 온다, 교육 메뉴면 열린 채 시작한다. 결과는 API 로 다시 읽어 견준다. 교육 글은 출력하지 않는다(같다/들었다/수만).
// 도구는 `flow_kit.dart`.
//
// 준비(infra/ 에서): bash ../app/tool/prepare_training_flow.sh → 마지막 줄의 --dart-define 들(실행마다 새로).
//   에뮬레이터는 `adb reverse tcp:8080 tcp:8080`·`tcp:9010`.
// 실행(app/ 에서):
//   SHOTS_DIR=... flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/training_flow_test.dart -d <기기> \
//     --dart-define=APP_ENV=dev --dart-define=API_BASE_URL=http://127.0.0.1:8080 <준비의 --dart-define 들>
//
// 직원 단계(6)는 같은 흐름 안에서 로그아웃하고 직원으로 다시 로그인해 화면에서 누른다(④-2a 흐름과 같다).

import 'package:chagocnote/app.dart';
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/design/bridge/glass_setup.dart';
import 'package:chagocnote/design/widgets/app_choice_chip.dart';
import 'package:chagocnote/design/widgets/app_name_note.dart';
import 'package:chagocnote/features/visit/api/record_models.dart';
import 'package:chagocnote/features/visit/api/training_models.dart';
import 'package:chagocnote/features/visit/state/visit_providers.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'flow_kit.dart';

const shopId = int.fromEnvironment('SHOP');
const visitA = int.fromEnvironment('VISIT_A');
const visitB = int.fromEnvironment('VISIT_B');
const visitC = int.fromEnvironment('VISIT_C');
const ownerName = String.fromEnvironment('OWNER');
const staffName = String.fromEnvironment('STAFF');

const programName = '입질 없는 미용';
const nextPlanText = '발톱 한 개 깎기';
const newOptionName = '새 한 것';

Finder chip(String label) =>
    find.byWidgetPredicate((w) => w is AppChoiceChip && w.label == label);

Future<RecordTraining?> trainingOf(int visitId) async =>
    (await container.read(visitApiProvider).detail(shopId, visitId))
        .record
        ?.training;

Future<TrainingForm> readForm() =>
    container.read(visitApiProvider).trainingForm(shopId);

/// 기록 화면을 연다 — 방문 상세를 거치지 않고 길로 간다.
Future<void> openRecord(int visitId) async {
  router.go('/home');
  await pumpFor(const Duration(milliseconds: 300));
  router.push('/visits/$visitId/record');
  await waitFor(find.byKey(ScreenKeys.visitRecord));
  await pumpFor(const Duration(seconds: 1));
}

/// [저장]을 누르고 기록 화면이 닫힐 때까지 기다린다.
Future<void> saveAndClose() async {
  await tap(btn(AppStrings.save));
  final end = DateTime.now().add(const Duration(seconds: 20));
  while (find.byKey(ScreenKeys.visitRecord).evaluate().isNotEmpty) {
    if (DateTime.now().isAfter(end)) {
      throw TestFailure('저장한 뒤에도 기록 화면이 닫히지 않았다');
    }
    await pumpFor(const Duration(milliseconds: 200));
  }
  await pumpFor(const Duration(milliseconds: 500));
}

void main() {
  binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('⑰-3a 완료 기준', timeout: const Timeout(Duration(minutes: 20)), (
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

    final form = await readForm();
    final activities = [
      for (final o in form.activities)
        if (!o.hidden) o,
    ];
    final situations = [
      for (final o in form.situations)
        if (!o.hidden) o,
    ];
    final situationLabels = {for (final o in situations) o.label};
    // 앞에 오는지 견주려면 이름이 겹치지 않는 항목이어야 한다. 기본 순서의 맨 앞이 아닌 것을 고른다.
    final pickedActivity = activities
        .skip(2)
        .firstWhere((o) => !situationLabels.contains(o.label));
    final situation = situations.first;
    const tensionA = 2;
    const reactionLevel = 4;
    var taps = 0;

    await step('1', 'A — 닫힌 줄에 프로그램·1회차 → 누르기 세 번 → [저장] → 항목·수·1회차', () async {
      await openRecord(visitA);
      final closed = p(AppStrings.trainingAddFor('$programName ${AppStrings.trainingSession(1)}'));
      await waitFor(closed);
      await shot('01a-closed-row');
      // 누르기 셋 — ① 더하기 줄 ② 한 것 칩 하나 ③ 긴장 정도 칸 하나. (굴리는 것은 누르기로 세지 않는다.)
      await tap(closed);
      taps++;
      await waitFor(find.byKey(const ValueKey('training-goal')));
      await tap(chip(pickedActivity.label));
      taps++;
      await tap(find.byKey(const ValueKey('level-tension-$tensionA')));
      taps++;
      await shot('01b-three-taps');
      soft(taps == 3, '누르기가 세 번이 아니다($taps)');
      await saveAndClose();
      final training = await trainingOf(visitA);
      soft(training != null, '교육 부분이 저장되지 않았다');
      soft(
        training?.activities.map((a) => a.id).toList().toString() == [pickedActivity.id].toString(),
        '고른 한 것이 기록에 없다',
      );
      soft(training?.tension == tensionA, '긴장 정도가 기록에 없다');
      soft(training?.sessionNo == 1 && training?.programId != null, '프로그램에 1회차로 이어지지 않았다');
      await shot('01c-saved');
    });

    await step('2', 'A 를 다시 열어 상황 하나에 수 → 다음에 할 것 → [저장] → 그날 전체는 그대로', () async {
      await openRecord(visitA);
      await waitFor(find.byKey(const ValueKey('training-goal')));
      await shot('02a-reopened');
      await tap(chip(situation.label));
      await tap(find.byKey(ValueKey('level-${situation.id}-$reactionLevel')));
      await enter('training-nextPlan', nextPlanText);
      await shot('02b-filled');
      await saveAndClose();
      final training = await trainingOf(visitA);
      soft(training?.tension == tensionA, '그날 전체 긴장 정도가 바뀌었다');
      soft(
        training != null &&
            training.reactions.length == 1 &&
            training.reactions.first.optionId == situation.id &&
            training.reactions.first.level == reactionLevel,
        '상황의 수가 기록에 없다',
      );
      soft(training?.nextPlan == nextPlanText, '다음에 할 것이 기록에 없다');
    });

    await step('3', 'B — 2회차, 목표에 A 의 다음에 할 것, A 에서 고른 한 것이 맨 앞 → [저장]', () async {
      await openRecord(visitB);
      final closed = p(AppStrings.trainingAddFor('$programName ${AppStrings.trainingSession(2)}'));
      await waitFor(closed);
      await shot('03a-closed-row');
      await tap(closed);
      await waitFor(find.byKey(const ValueKey('training-goal')));
      soft(fieldText('training-goal') == nextPlanText, '목표 칸이 A 의 다음에 할 것과 다르다');
      await reveal(chip(pickedActivity.label));
      Offset? top(String label) {
        final f = chip(label);
        return f.evaluate().isEmpty ? null : t.getTopLeft(f.first);
      }
      final picked = top(pickedActivity.label);
      var first = picked != null;
      for (final o in activities) {
        if (o.id == pickedActivity.id || situationLabels.contains(o.label)) continue;
        final other = top(o.label);
        if (other == null || picked == null) continue;
        final before = other.dy < picked.dy || (other.dy == picked.dy && other.dx < picked.dx);
        if (before) first = false;
      }
      soft(first, '고른 한 것이 한 것 칩들의 맨 앞이 아니다');
      await shot('03b-opened');
      await saveAndClose();
      final training = await trainingOf(visitB);
      soft(training?.sessionNo == 2, '2회차로 이어지지 않았다');
      soft(training?.goal == nextPlanText, '목표가 기록에 같게 남지 않았다');
    });

    await step('4', 'C(교육 메뉴) — 열린 채 시작 → 누르기 두 번 → [저장]', () async {
      await openRecord(visitC);
      await waitFor(find.byKey(const ValueKey('training-goal')));
      soft(
        find.textContaining(AppStrings.trainingAdd).evaluate().isEmpty,
        '교육 부분이 열렸는데 닫힌 줄이 남아 있다',
      );
      await shot('04a-open-at-start');
      var c = 0;
      await tap(chip(pickedActivity.label));
      c++;
      await tap(find.byKey(const ValueKey('level-tension-3')));
      c++;
      soft(c == 2, '누르기가 두 번이 아니다($c)');
      await saveAndClose();
      final training = await trainingOf(visitC);
      soft(training != null && training.tension == 3, '교육 메뉴 방문의 교육 부분이 저장되지 않았다');
    });

    await step('5', 'B — [빼기] → 묻는 시트 → [교육 기록 빼기] → [저장] → 교육 부분 없음', () async {
      await openRecord(visitB);
      await waitFor(find.byKey(const ValueKey('training-goal')));
      await tap(p(AppStrings.trainingRemove));
      await waitFor(btn(AppStrings.trainingRemoveConfirm));
      await shot('05a-remove-ask');
      await tap(btn(AppStrings.trainingRemoveConfirm));
      await pumpFor(const Duration(milliseconds: 600));
      soft(
        find.byKey(const ValueKey('training-goal')).evaluate().isEmpty,
        '빼도 교육 부분이 닫히지 않았다',
      );
      await saveAndClose();
      soft(await trainingOf(visitB) == null, '뺀 뒤 저장했는데 교육 부분이 남아 있다');
    });

    await step('6', '직원 — A 의 기록에서 `+` 로 한 것 항목을 더하면 양식의 목록에 생긴다', () async {
      await logout();
      await login(staffName);
      await openRecord(visitA);
      await waitFor(find.byKey(const ValueKey('add-activity')));
      await tap(find.byKey(const ValueKey('add-activity')));
      await waitFor(find.byKey(const ValueKey('option-name')));
      await shot('06a-add-sheet');
      await t.enterText(find.byKey(const ValueKey('option-name')), newOptionName);
      await pumpFor(const Duration(milliseconds: 400));
      await tap(btn(AppStrings.trainingOptionSubmit));
      await pumpFor(const Duration(seconds: 1));
      await shot('06b-added');
      final after = await readForm();
      soft(
        after.activities.any((o) => o.label == newOptionName),
        '더한 항목이 양식의 목록에 없다',
      );
      soft(
        after.activities.length == form.activities.length + 1,
        '항목이 하나 늘지 않았다',
      );
    });

    await step('7', 'A 의 상세에 교육 카드(프로그램·회차, 한 것)', () async {
      await openVisit(visitA);
      await waitFor(
        find.byWidgetPredicate(
          (w) => w is AppNameNote && w.name == programName && w.note == AppStrings.trainingSession(1),
        ),
      );
      await shot('07-detail-card');
    });

    debugPrint('===== 결과 =====');
    for (final r in results) {
      debugPrint(r);
    }
    expect(results.where((r) => r.startsWith('FAIL')), isEmpty);
  });
}
