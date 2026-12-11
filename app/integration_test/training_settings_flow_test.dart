// ⑰-3c 완료 기준 — 실제 백엔드에 붙은 앱을 시뮬레이터에서 조작해 교육 기록 설정(기본 칸의 이름·끄기, 한 것 목록의
// 더하기·▲·끄기, 매장이 더한 칸), 알림장 설정의 교육 구역, 기록 화면이 그 설정을 따르는지, 알림장 미리 보기의 교육
// 부분, 보호자만의 방문의 매장 칸, 직원의 읽기 전용을 센다. 결과는 API 로 다시 읽어 견준다.
// 교육 글·매장 칸의 값·항목과 칸의 이름은 출력하지 않는다(같다/들었다/수만) — 글자로 찾는 것도 설명에 글이 실리지
// 않는 술어로 찾는다. 도구는 `flow_kit.dart`.
//
// 준비(infra/ 에서): bash ../app/tool/prepare_training_settings_flow.sh → 마지막 줄의 --dart-define 들(실행마다 새로).
//   에뮬레이터는 `adb reverse tcp:8080 tcp:8080`.
// 실행(app/ 에서):
//   SHOTS_DIR=... flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/training_settings_flow_test.dart -d <기기> \
//     --dart-define=APP_ENV=dev --dart-define=API_BASE_URL=http://127.0.0.1:8080 <준비의 --dart-define 들>
//
// 직원 단계(8)는 같은 흐름 안에서 로그아웃하고 직원으로 다시 로그인해 화면에서 본다(④-2a 흐름과 같다).
// 알림장은 미리 보기까지만 연다 — 보내지 않는다.

import 'package:chagocnote/app.dart';
import 'package:chagocnote/core/error/api_exception.dart';
import 'package:chagocnote/core/error/error_messages.dart';
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/design/bridge/glass_setup.dart';
import 'package:chagocnote/design/widgets/app_button.dart';
import 'package:chagocnote/design/widgets/app_choice_chip.dart';
import 'package:chagocnote/design/widgets/app_switch.dart';
import 'package:chagocnote/design/widgets/pressable.dart';
import 'package:chagocnote/features/visit/api/record_models.dart';
import 'package:chagocnote/features/visit/api/training_models.dart';
import 'package:chagocnote/features/visit/api/visit_models.dart';
import 'package:chagocnote/features/visit/screens/record_training_section.dart';
import 'package:chagocnote/features/visit/state/report_providers.dart';
import 'package:chagocnote/features/visit/state/visit_providers.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'flow_kit.dart';

const shopId = int.fromEnvironment('SHOP');
const actId = int.fromEnvironment('ACT');
const bathId = int.fromEnvironment('BATH');
const visitA = int.fromEnvironment('VISIT_A');
const visitB = int.fromEnvironment('VISIT_B');
const ownerName = String.fromEnvironment('OWNER');
const staffName = String.fromEnvironment('STAFF');

// 지어낸 이름·글이다 — 단계 이름과 실패 문구에는 적지 않는다.
const goalName = '이번 목표';
const newOption = '산책 줄 걷기';
const numberLabel = '기다린 시간';
const numberUnit = '초';
const groomingLabel = '빗질 메모';
const goalText = '드라이어 소리에 익숙해지기';
const groomingText = '엉킨 털 조금';
const staffOption = '켄넬 들어가기';

/// 글이 꼭 같은 Text — `find.text` 와 달리 찾지 못해도 설명에 글이 실리지 않는다.
Finder textIs(String s) =>
    find.byWidgetPredicate((w) => w is Text && w.data == s);
Finder pressStarts(String s) => find.byWidgetPredicate(
  (w) => w is Pressable && (w.semanticLabel ?? '').startsWith(s),
);
Finder chip(String label) =>
    find.byWidgetPredicate((w) => w is AppChoiceChip && w.label == label);
Finder switchOf(String label) =>
    find.byWidgetPredicate((w) => w is AppSwitch && w.semanticLabel == label);
Finder within(Finder of, Finder f) => find.descendant(of: of, matching: f);

/// 기록 화면의 교육 부분 안 — 메뉴 칩과 같은 이름을 피한다.
Finder inTraining(Finder f) => within(find.byType(RecordTrainingSection), f);

/// 화면 밖에 미리 그려 둔 것까지 찾는다 — 목록은 보이는 자리 밖의 줄을 찾기에서 빼므로, 없음을 볼 때 쓴다.
Finder anywhere(Finder of, Finder f) =>
    find.descendant(of: of, matching: f, skipOffstage: false);
Finder inTrainingAll(Finder f) =>
    anywhere(find.byType(RecordTrainingSection, skipOffstage: false), f);

/// 알림장 미리 보기의 `오늘의 교육` 카드 안의 줄(`report-line-{이름}`).
Finder previewLine(String name) => within(
  find.byKey(const ValueKey('report-section-training')),
  find.byKey(ValueKey('report-line-$name')),
);

Future<TrainingForm> readForm() =>
    container.read(visitApiProvider).trainingForm(shopId);
Future<VisitDetail> detailOf(int visitId) =>
    container.read(visitApiProvider).detail(shopId, visitId);

/// 보이는 차례 — `position` 다음 `id`.
List<T> ordered<T>(List<T> items, int Function(T) position, int Function(T) id) =>
    [...items]..sort((a, b) {
      final byPosition = position(a).compareTo(position(b));
      return byPosition != 0 ? byPosition : id(a).compareTo(id(b));
    });
List<TrainingOption> orderedOptions(List<TrainingOption> items) =>
    ordered(items, (o) => o.position, (o) => o.id);

/// [ok] 가 참이 될 때까지 기다린다.
Future<void> until(bool Function() ok, String what) async {
  final end = DateTime.now().add(const Duration(seconds: 20));
  while (!ok()) {
    if (DateTime.now().isAfter(end)) throw TestFailure(what);
    await pumpFor(const Duration(milliseconds: 200));
  }
}

bool switchIs(Finder f, bool value) =>
    f.evaluate().isNotEmpty && t.widget<AppSwitch>(f.first).value == value;

Future<void> gone(Finder f, String what) => until(() => f.evaluate().isEmpty, what);

/// 시트의 [index] 번째 글 칸에 적고 키보드를 내린다.
Future<void> typeAt(int index, String text) async {
  final f = find.byType(TextField);
  await until(() => f.evaluate().length > index, '시트의 글 칸이 없다');
  await t.enterText(f.at(index), text);
  FocusManager.instance.primaryFocus?.unfocus();
  await pumpFor(const Duration(milliseconds: 500));
}

/// 설정 목록을 거쳐 [row] 줄의 화면을 연다.
Future<void> openSettings(String row, Key screen) async {
  router.go('/home');
  await pumpFor(const Duration(milliseconds: 300));
  router.push('/settings');
  await waitFor(find.byKey(ScreenKeys.settings));
  await tap(p(row));
  await waitFor(find.byKey(screen));
  await pumpFor(const Duration(seconds: 1));
}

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
  await gone(find.byKey(ScreenKeys.visitRecord), '저장한 뒤에도 기록 화면이 닫히지 않았다');
  await pumpFor(const Duration(milliseconds: 500));
}

/// [f] 가 기록 화면의 세로 목록이 보이는 자리 안에 다 들었는가.
bool shownInRecord(Finder f) {
  if (f.evaluate().isEmpty) return false;
  final list = within(
    find.byKey(ScreenKeys.visitRecord),
    find.byWidgetPredicate((w) => w is ListView && w.scrollDirection == Axis.vertical),
  );
  if (list.evaluate().isEmpty) return false;
  final view = t.getRect(list.first);
  final rect = t.getRect(f.first);
  return rect.top >= view.top - 1 && rect.bottom <= view.bottom + 1;
}

void main() {
  binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('⑰-3c 완료 기준', timeout: const Timeout(Duration(minutes: 20)), (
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

    final before = await readForm();
    final defaults = orderedOptions(before.activities);
    final goalLabel = before.fields[fieldGoal]!.label;
    final stoppedLabel = before.fields[fieldStopped]!.label;
    final tensionLabel = before.fields[fieldTension]!.label;
    // 끌 기본 항목 — 방문 A 에서 고른 것(끄더라도 칩에 남는다)이 아닌 것.
    final hiddenOption = defaults.firstWhere((o) => o.code != null && o.id != actId);
    var newOptionId = 0;
    var numberFieldId = 0;
    var groomingFieldId = 0;

    await step('1', '설정 → 교육 기록 — 목표의 이름을 바꾸고 멈춤을 끈다 → 아홉 칸에서 그 둘만 바뀌었다', () async {
      await openSettings(AppStrings.settingsTraining, ScreenKeys.trainingSettings);
      await waitFor(switchOf(stoppedLabel));
      soft(textIs(AppStrings.trainingSettingsOwnerOnly).evaluate().isEmpty, '사장에게 읽기 전용 안내가 보인다');
      await shot('01a-training-settings');
      await tap(within(find.byKey(ScreenKeys.trainingSettings), textIs(goalLabel)));
      await typeAt(0, goalName);
      await shot('01b-name-sheet');
      await tap(btn(AppStrings.save));
      await waitFor(textIs(goalName));
      // 다시 읽기가 끝난 뒤에 누른다 — 읽는 중의 누름은 받지 않는다.
      await pumpFor(const Duration(seconds: 1));
      await tap(switchOf(stoppedLabel));
      await until(() => switchIs(switchOf(stoppedLabel), false), '멈춤 스위치가 꺼지지 않았다');
      await shot('01c-renamed-stopped-off');
      final after = await readForm();
      soft(after.fields.length == 9, '기본 칸이 아홉이 아니다');
      for (final b in before.fieldList) {
        final a = after.fields[b.code];
        if (a == null) {
          soft(false, '기본 칸 하나가 사라졌다');
          continue;
        }
        final label = b.code == fieldGoal ? goalName : b.label;
        final hidden = b.code == fieldStopped ? true : b.hidden;
        soft(
          a.label == label && a.hidden == hidden && a.reportVisible == b.reportVisible,
          '기본 칸의 이름·끄기·알림장 값이 바란 것과 다르다',
        );
      }
    });

    await step('2', '한 것 — 항목 더하기 → 새 항목을 ▲ 로 한 칸 → 기본 항목 하나를 끈다 → 차례·끄기가 같다', () async {
      await tap(pressStarts('${AppStrings.trainingListActivity} · '));
      await waitFor(find.byKey(ScreenKeys.trainingOptions));
      await waitFor(find.byKey(ValueKey('option-${defaults.last.id}')));
      await tap(btn(AppStrings.trainingOptionAdd));
      await typeAt(0, newOption);
      await tap(btn(AppStrings.save));
      await waitFor(within(find.byKey(ScreenKeys.trainingOptions), textIs(newOption)));
      final added = (await readForm()).activities.where((o) => o.label == newOption).toList();
      soft(added.length == 1, '더한 항목이 양식에 하나가 아니다');
      if (added.isEmpty) throw TestFailure('더한 항목이 양식에 없다');
      newOptionId = added.single.id;
      final newRow = find.byKey(ValueKey('option-$newOptionId'));
      final lastRow = find.byKey(ValueKey('option-${defaults.last.id}'));
      await waitFor(newRow);
      soft(t.getTopLeft(newRow).dy > t.getTopLeft(lastRow).dy, '더한 항목이 맨 끝에 있지 않다');
      await shot('02a-added');
      await pumpFor(const Duration(seconds: 1));
      await tap(find.byKey(ValueKey('move-up-$newOptionId')));
      await until(
        () => t.getTopLeft(newRow).dy < t.getTopLeft(lastRow).dy,
        '▲ 를 눌러도 새 항목이 올라가지 않았다',
      );
      await pumpFor(const Duration(seconds: 1));
      final hideSwitch = within(
        find.byKey(ValueKey('option-${hiddenOption.id}')),
        find.byType(AppSwitch),
      );
      await tap(hideSwitch);
      await until(() => switchIs(hideSwitch, false), '기본 항목의 스위치가 꺼지지 않았다');
      await shot('02b-moved-hidden');
      final after = orderedOptions((await readForm()).activities);
      final expected = [
        for (final o in defaults.take(defaults.length - 1)) o.id,
        newOptionId,
        defaults.last.id,
      ];
      soft(
        after.map((o) => o.id).join(',') == expected.join(','),
        '양식의 한 것 차례가 바란 차례가 아니다',
      );
      soft(
        after.every((o) => o.hidden == (o.id == hiddenOption.id)),
        '끈 항목이 하나(고른 기본 항목)가 아니다',
      );
      soft(
        after.where((o) => o.code != null).length == defaults.length,
        '기본 항목의 수가 바뀌었다',
      );
      // 왼쪽 끝을 밀어 뒤로 간다(iOS) — 화면 전환이 살아 있는지 흐름에서도 본다.
      await swipeBack();
      await waitFor(find.byKey(ScreenKeys.trainingSettings));
    });

    await step('3', '매장이 더한 칸 — 교육 부분에 수 칸(단위·알림장에 보이기), 미용 부분에 글 칸', () async {
      await tap(pressStarts('${AppStrings.recordSectionTraining} · '));
      await waitFor(find.byKey(ScreenKeys.recordFields));
      await waitFor(btn(AppStrings.recordFieldAdd));
      await pumpFor(const Duration(milliseconds: 500));
      await tap(btn(AppStrings.recordFieldAdd));
      await tap(chip(AppStrings.recordFieldKindNumber));
      await typeAt(0, numberLabel);
      await typeAt(1, numberUnit);
      await tap(switchOf(AppStrings.recordFieldReportVisible));
      soft(switchIs(switchOf(AppStrings.recordFieldReportVisible), true), '알림장에 보이기가 켜지지 않았다');
      await shot('03a-number-sheet');
      await tap(btn(AppStrings.save));
      await waitFor(within(find.byKey(ScreenKeys.recordFields), textIs(numberLabel)));
      await shot('03b-training-fields');
      await tap(p(AppStrings.back));
      await waitFor(find.byKey(ScreenKeys.trainingSettings));
      await tap(pressStarts('${AppStrings.recordSectionGrooming} · '));
      await waitFor(find.byKey(ScreenKeys.recordFields));
      await waitFor(btn(AppStrings.recordFieldAdd));
      await pumpFor(const Duration(milliseconds: 500));
      await tap(btn(AppStrings.recordFieldAdd));
      await typeAt(0, groomingLabel);
      await tap(btn(AppStrings.save));
      await waitFor(within(find.byKey(ScreenKeys.recordFields), textIs(groomingLabel)));
      await shot('03c-grooming-fields');
      final form = await readForm();
      final training = form.trainingFields;
      final grooming = form.groomingFields;
      soft(training.length == 1 && grooming.length == 1, '매장 칸이 부분마다 하나가 아니다');
      if (training.isNotEmpty) {
        final f = training.single;
        numberFieldId = f.id;
        soft(
          f.label == numberLabel && f.kind == FieldKind.number && f.unit == numberUnit && f.reportVisible,
          '교육 부분의 칸이 적은 이름·수·단위·알림장에 보이기가 아니다',
        );
      }
      if (grooming.isNotEmpty) {
        final f = grooming.single;
        groomingFieldId = f.id;
        soft(
          f.label == groomingLabel && f.kind == FieldKind.text && f.unit == null && !f.reportVisible,
          '미용 부분의 칸이 적은 이름·글 칸이 아니다',
        );
      }
      await tap(p(AppStrings.back));
      await waitFor(find.byKey(ScreenKeys.trainingSettings));
      soft(
        p(AppStrings.trainingCountLine(AppStrings.recordSectionTraining, 1)).evaluate().isNotEmpty &&
            p(AppStrings.trainingCountLine(AppStrings.recordSectionGrooming, 1)).evaluate().isNotEmpty,
        '첫 화면의 매장 칸 수가 1개가 아니다',
      );
    });

    await step('4', '알림장 설정의 교육 — 긴장 정도를 켠다 → 멈춤은 눌리지 않는다 → 보호자가 받는 모습에 긴장 정도 줄', () async {
      await openSettings(AppStrings.settingsReport, ScreenKeys.reportSettings);
      final section = find.byKey(const ValueKey('report-training-section'));
      final tension = within(section, switchOf(tensionLabel));
      final stopped = within(section, switchOf(stoppedLabel));
      final preview = find.byKey(const ValueKey('report-training-preview'));
      Finder previewTension() =>
          within(preview, find.byKey(const ValueKey('report-line-tension')));
      await reveal(tension);
      soft(switchIs(tension, false), '긴장 정도가 처음부터 켜져 있다');
      await reveal(preview);
      soft(previewTension().evaluate().isEmpty, '켜기 전에 보호자가 받는 모습에 긴장 정도 줄이 있다');
      await tap(tension);
      await until(() => switchIs(tension, true), '긴장 정도 스위치가 켜지지 않았다');
      await reveal(stopped);
      soft(t.widget<AppSwitch>(stopped).onChanged == null, '기록에서 끈 멈춤의 스위치가 눌린다');
      soft(
        within(section, textIs(AppStrings.reportTrainingFieldHidden)).evaluate().length == 1,
        '끈 칸의 까닭 한 줄이 하나가 아니다',
      );
      // 눌러 본다 — 아무것도 보내지 않아야 한다(아래에서 서버 값으로 본다).
      await t.ensureVisible(stopped);
      await t.tap(stopped, warnIfMissed: false);
      await pumpFor(const Duration(seconds: 1));
      await reveal(previewTension());
      soft(
        within(preview, find.byKey(const ValueKey('report-line-stopped'))).evaluate().isEmpty,
        '보호자가 받는 모습에 멈춤 줄이 있다',
      );
      await t.ensureVisible(previewTension());
      await pumpFor(const Duration(milliseconds: 300));
      await shot('04a-report-training');
      final form = await readForm();
      soft(form.fields[fieldTension]!.reportVisible, '서버의 긴장 정도가 알림장에 켜지지 않았다');
      soft(!form.fields[fieldStopped]!.reportVisible, '눌리지 않아야 할 멈춤이 알림장에 켜졌다');
      soft(form.fields[fieldGoal]!.label == goalName, '알림장 설정이 바꾼 목표의 이름을 되돌렸다');
    });

    await step('5', '방문 A 의 기록 — 바꾼 이름·멈춤 없음·새 항목·끈 항목 없음 → 틀린 수 [저장] → 그 칸과 문구 → 30 [저장]', () async {
      await openRecord(visitA);
      await waitFor(inTraining(find.byKey(const ValueKey('training-goal'))));
      soft(inTraining(textIs(goalName)).evaluate().isNotEmpty, '목표 칸의 이름이 바꾼 이름이 아니다');
      soft(inTrainingAll(textIs(goalLabel)).evaluate().isEmpty, '목표 칸에 기본 이름이 남았다');
      soft(
        inTrainingAll(textIs(stoppedLabel)).evaluate().isEmpty &&
            inTrainingAll(switchOf(AppStrings.trainingStoppedText)).evaluate().isEmpty,
        '끈 멈춤 칸이 보인다',
      );
      soft(inTraining(chip(newOption)).evaluate().isNotEmpty, '더한 항목이 칩에 없다');
      soft(inTrainingAll(chip(hiddenOption.label)).evaluate().isEmpty, '끈 항목이 칩에 있다');
      await shot('05a-record');
      await enter('training-goal', goalText);
      final number = find.byKey(ValueKey('field-$numberFieldId'));
      // 수 칸은 숫자와 점만 받는다(글자는 칸에 들어가지 않는다) — 소수 두 자리로 틀린 수를 만든다.
      await enter('field-$numberFieldId', '1.25');
      await tap(btn(AppStrings.save));
      await waitFor(find.text(AppStrings.fieldNumberInvalid));
      await pumpFor(const Duration(milliseconds: 500));
      soft(find.byKey(ScreenKeys.visitRecord).evaluate().isNotEmpty, '틀린 수인데 기록 화면이 닫혔다');
      soft(shownInRecord(number), '틀린 수 칸이 화면에 보이지 않는다');
      soft(shownInRecord(find.text(AppStrings.fieldNumberInvalid)), '틀린 수 문구가 화면에 보이지 않는다');
      await shot('05b-bad-number');
      final unchanged = await detailOf(visitA);
      soft(
        unchanged.record?.fieldValues.every((v) => v.fieldId != numberFieldId) ?? true,
        '틀린 수인데 저장됐다',
      );
      // 같은 칸에 다시 적는다 — 테스트 바인딩은 앞서 적은 칸이면 입력 연결을 다시 붙이지 않아, 먼저 눌러 칸을 고른다.
      await tap(number);
      await enter('field-$numberFieldId', '30');
      await saveAndClose();
      final record = (await detailOf(visitA)).record;
      final value = record?.fieldValues.where((v) => v.fieldId == numberFieldId).toList() ?? const [];
      soft(value.length == 1 && value.single.number == 30, '수 칸의 값이 30 으로 저장되지 않았다');
      final training = record?.training;
      soft(training?.goal == goalText, '목표가 적은 글로 저장되지 않았다');
      soft(
        training != null &&
            training.activities.map((a) => a.id).join(',') == '$actId' &&
            training.reactions.length == 1 &&
            training.reactions.single.optionId == bathId &&
            training.tension == 2 &&
            !training.stopped,
        '저장된 한 것·상황·긴장 정도·멈춤이 바뀌었다',
      );
    });

    await step('6', '방문 A 의 알림장 미리 보기 — 오늘의 교육(웹 차례·긴장 정도·수 칸·멈춤 없음) → [보내기]가 된다 → 미리보기 API 와 같다', () async {
      router.go('/home');
      await pumpFor(const Duration(milliseconds: 300));
      router.push('/visits/$visitA/report');
      await waitFor(find.byKey(ScreenKeys.reportPreview));
      await reveal(find.byKey(const ValueKey('report-section-training')));
      await t.ensureVisible(find.byKey(const ValueKey('report-section-training')));
      await pumpFor(const Duration(milliseconds: 500));
      await shot('06a-preview');
      final api = await container.read(reportApiProvider).preview(shopId, visitA);
      final tr = api.training;
      soft(tr != null, '미리보기 API 에 교육 부분이 없다');
      soft(textIs(AppStrings.reportTrainingTitle).evaluate().length == 1, '오늘의 교육 제목이 하나가 아니다');
      const order = ['program', 'goal', 'activities', 'tension', 'reactions', 'stopped', 'homework', 'extras'];
      final sentByApi = {
        'program': tr?.program != null,
        'goal': tr?.goal != null,
        'activities': tr?.activities != null,
        'tension': tr?.tension != null,
        'reactions': tr?.reactions != null,
        'stopped': tr?.stopped != null,
        'homework': tr?.homework != null,
        'extras': tr?.extras.isNotEmpty ?? false,
      };
      for (final name in order) {
        soft(
          previewLine(name).evaluate().isNotEmpty == sentByApi[name],
          '미리 보기의 $name 줄이 있고 없음이 API 와 다르다',
        );
      }
      // 이 방문에서 나가야 할 줄과 나가지 않아야 할 줄.
      for (final name in ['goal', 'activities', 'tension', 'extras']) {
        soft(previewLine(name).evaluate().isNotEmpty, '미리 보기에 $name 줄이 없다');
      }
      soft(previewLine('stopped').evaluate().isEmpty, '미리 보기에 멈춤 줄이 있다');
      final shown = [
        for (final name in order)
          if (previewLine(name).evaluate().isNotEmpty) name,
      ];
      final ys = [for (final name in shown) t.getTopLeft(previewLine(name)).dy];
      var sorted = true;
      for (var i = 1; i < ys.length; i++) {
        if (ys[i] <= ys[i - 1]) sorted = false;
      }
      soft(sorted, '미리 보기의 줄 차례가 웹 차례가 아니다');
      if (tr != null) {
        final goal = tr.goal;
        soft(
          goal != null &&
              goal.label == goalName &&
              goal.text == goalText &&
              within(previewLine('goal'), textIs(goal.label)).evaluate().isNotEmpty &&
              within(previewLine('goal'), textIs(goal.text)).evaluate().isNotEmpty,
          '목표 줄이 API·바꾼 이름·적은 글과 다르다',
        );
        final activities = tr.activities;
        soft(
          activities != null &&
              within(previewLine('activities'), textIs(activities.items.join(' · '))).evaluate().isNotEmpty,
          '한 것 줄이 API 와 다르다',
        );
        final tension = tr.tension;
        soft(
          tension != null &&
              tension.level == 2 &&
              within(previewLine('tension'), textIs(tension.label)).evaluate().isNotEmpty &&
              within(previewLine('tension'), textIs('${tension.level} ${tension.name}')).evaluate().isNotEmpty,
          '긴장 정도 줄이 API 와 다르다',
        );
        soft(
          tr.extras.length == 1 &&
              tr.extras.single.label == numberLabel &&
              tr.extras.single.value == '30$numberUnit' &&
              within(previewLine('extras'), textIs(tr.extras.single.label)).evaluate().isNotEmpty &&
              within(previewLine('extras'), textIs(tr.extras.single.value)).evaluate().isNotEmpty,
          '수 칸 줄이 API·30초와 다르다',
        );
      }
      soft(api.extras.isEmpty, '미용 부분의 보이는 매장 칸이 생겼다');
      soft(
        find.byKey(const ValueKey('report-section-extras'), skipOffstage: false).evaluate().isEmpty,
        '미용 부분의 매장 칸 카드가 있다',
      );
      soft(api.media.isEmpty && api.careNote == null, '방문 A 에 사진·케어 메모가 있다');
      final empty = messageFor(ApiException(statusCode: 422, code: 'REPORT_EMPTY', message: ''));
      soft(find.text(empty).evaluate().isEmpty, '빈 알림장 문구가 보인다');
      final send = btn(AppStrings.reportSend);
      await reveal(send);
      soft(t.widget<AppButton>(send).onPressed != null, '[보내기]가 눌리지 않는다');
      await shot('06b-preview-send');
    });

    await step('7', '방문 B(보호자만) — 기록 화면에 미용 부분의 글 칸 → 적고 [저장] → field_values 에 들었다', () async {
      await openRecord(visitB);
      final field = find.byKey(ValueKey('field-$groomingFieldId'));
      // 미용 부분의 매장 칸은 폼 아래쪽이다 — 내려 가며 찾는다.
      await reveal(field);
      await t.ensureVisible(field);
      await pumpFor(const Duration(milliseconds: 300));
      soft(find.byType(RecordTrainingSection, skipOffstage: false).evaluate().isEmpty, '보호자만의 방문에 교육 부분이 있다');
      soft(
        find.textContaining(AppStrings.trainingAdd, skipOffstage: false).evaluate().isEmpty,
        '보호자만의 방문에 교육 기록 더하기 줄이 있다',
      );
      soft(within(find.byKey(ScreenKeys.visitRecord), textIs(groomingLabel)).evaluate().isNotEmpty, '글 칸의 이름이 없다');
      await shot('07a-guardian-only');
      await enter('field-$groomingFieldId', groomingText);
      await saveAndClose();
      final record = (await detailOf(visitB)).record;
      soft(
        record?.fieldValues.any((v) => v.fieldId == groomingFieldId && v.text == groomingText) ?? false,
        '적은 글이 field_values 에 없다',
      );
      soft(record?.training == null, '보호자만의 방문에 교육 부분이 저장됐다');
    });

    await step('8', '직원 — 교육 기록 설정은 읽기 전용(안내 한 줄, 스위치·더하기가 눌리지 않는다) → 기록 화면의 + 로는 더한다', () async {
      await logout();
      await login(staffName);
      await openSettings(AppStrings.settingsTraining, ScreenKeys.trainingSettings);
      final screen = find.byKey(ScreenKeys.trainingSettings);
      await waitFor(within(screen, textIs(goalName)));
      soft(textIs(AppStrings.trainingSettingsOwnerOnly).evaluate().length == 1, '읽기 전용 안내 한 줄이 없다');
      final switches = within(screen, find.byType(AppSwitch));
      soft(switches.evaluate().length == 8, '기록 칸의 스위치가 여덟이 아니다');
      soft(
        switches.evaluate().every((e) => (e.widget as AppSwitch).onChanged == null),
        '직원에게 기록 칸의 스위치가 눌린다',
      );
      await tap(within(screen, textIs(goalName)));
      await pumpFor(const Duration(milliseconds: 500));
      soft(find.byType(TextField).evaluate().isEmpty, '직원에게 이름 시트가 열렸다');
      await shot('08a-staff-settings');
      await tap(pressStarts('${AppStrings.trainingListActivity} · '));
      final options = find.byKey(ScreenKeys.trainingOptions);
      await waitFor(options);
      await waitFor(find.byKey(ValueKey('option-$newOptionId')));
      soft(t.widget<AppButton>(btn(AppStrings.trainingOptionAdd)).onPressed == null, '직원에게 항목 더하기가 눌린다');
      soft(
        within(options, find.byType(AppSwitch)).evaluate().every((e) => (e.widget as AppSwitch).onChanged == null),
        '직원에게 항목 스위치가 눌린다',
      );
      soft(
        within(options, find.byWidgetPredicate((w) => w is Pressable && w.onTap != null && (w.semanticLabel ?? '').isNotEmpty && w.semanticLabel != AppStrings.back))
            .evaluate()
            .isEmpty,
        '직원에게 항목의 이름·▲▼ 가 눌린다',
      );
      await shot('08b-staff-options');
      final count = (await readForm()).activities.length;
      await openRecord(visitA);
      await waitFor(find.byKey(const ValueKey('add-activity')));
      await tap(find.byKey(const ValueKey('add-activity')));
      await waitFor(find.byKey(const ValueKey('option-name')));
      await t.enterText(find.byKey(const ValueKey('option-name')), staffOption);
      await pumpFor(const Duration(milliseconds: 400));
      await tap(btn(AppStrings.trainingOptionSubmit));
      await waitFor(inTraining(chip(staffOption)));
      await shot('08c-staff-added');
      final after = await readForm();
      soft(after.activities.where((o) => o.label == staffOption).length == 1, '직원이 더한 항목이 양식에 없다');
      soft(after.activities.length == count + 1, '항목이 하나 늘지 않았다');
    });

    debugPrint('===== 결과 =====');
    for (final r in results) {
      debugPrint(r);
    }
    expect(results.where((r) => r.startsWith('FAIL')), isEmpty);
  });
}
