// 쉬는 아이 완료 기준 — 실제 백엔드에 붙은 앱을 시뮬레이터에서 조작해, 저절로 쉬는 아이(콩이)가 고객 탭에서 숨고
// [쉬는 아이 포함]으로 돌아오고, 상세에 까닭 한 줄이 보이고, 예약 설정의 스위치·개월 수가 목록을 곧바로 바꾸고,
// 직접 쉬게 두고 되돌릴 수 있고, 예약 화면의 아이 고르기에는 쉬는 아이가 그대로 있고 예약을 잡으면 돌아오는지 확인한다.
// 도구는 `flow_kit.dart`.
//
// 준비(infra/ 에서): bash ../app/tool/prepare_resting_flow.sh → 마지막 줄의 --dart-define 들(실행마다 새로).
//   준비 스크립트는 개발 DB 에서 콩이 한 마리의 등록한 날(pets.created_at)만 8개월 전으로 돌린다.
//   에뮬레이터는 `adb reverse tcp:8080 tcp:8080`·`tcp:9010`.
// 실행(app/ 에서):
//   SHOTS_DIR=... flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/resting_flow_test.dart -d <기기> \
//     --dart-define=APP_ENV=dev --dart-define=API_BASE_URL=http://127.0.0.1:8080 <준비의 --dart-define 들>

import 'package:chagocnote/app.dart';
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/design/bridge/glass_setup.dart';
import 'package:chagocnote/design/widgets/app_button.dart';
import 'package:chagocnote/design/widgets/app_switch.dart';
import 'package:chagocnote/design/widgets/pressable.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'flow_kit.dart';

const ownerName = String.fromEnvironment('OWNER');
const kong = int.fromEnvironment('KONG');
const dubu = int.fromEnvironment('DUBU');

bool has(Finder f) => f.evaluate().isNotEmpty;

Finder switchOf(String label) =>
    find.byWidgetPredicate((w) => w is AppSwitch && w.semanticLabel == label);

/// 열린 시트를 바깥을 눌러 닫는다.
Future<void> dismissSheet() async {
  await t.tapAt(const Offset(20, 80));
  await pumpFor(const Duration(milliseconds: 600));
}

/// 위에 쌓은 화면을 닫고 고객 탭으로 돌아온다.
Future<void> backToList() async {
  router.pop();
  await pumpFor(const Duration(milliseconds: 1200));
}

/// 설정 칸의 개월 수를 [from] → [to] 로 바꾼다.
Future<void> changeMonths(int from, int to) async {
  await tap(find.text(AppStrings.monthsUnit(from)));
  await waitFor(btn(AppStrings.save));
  final key = to > from ? AppStrings.stepUp : AppStrings.stepDown;
  for (var i = 0; i < (to - from).abs(); i++) {
    await tap(find.bySemanticsLabel(key));
  }
  await tap(btn(AppStrings.save));
  await pumpFor(const Duration(seconds: 1));
}

void main() {
  binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('쉬는 아이 완료 기준', timeout: const Timeout(Duration(minutes: 10)), (tester) async {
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

    await step('Z1', '고객 탭에 두부·보리만 — [쉬는 아이 포함]을 켜면 콩이가 칩과 함께, 끈다', () async {
      await tap(find.text(AppStrings.tabCustomers));
      await waitFor(find.text('두부'));
      await pumpFor(const Duration(seconds: 1));
      soft(has(find.text('보리')), '보리가 없다');
      soft(!has(find.text('콩이')), '숨겨야 할 콩이가 보인다');
      await shot('Z1-hidden');
      await tap(find.text(AppStrings.includeResting));
      await waitFor(find.text('콩이'));
      soft(has(find.text(AppStrings.restingBadge)), '콩이의 쉬는 아이 칩이 없다');
      await shot('Z1-included');
      await tap(find.text(AppStrings.includeResting));
      await pumpFor(const Duration(seconds: 1));
      soft(!has(find.text('콩이')), '포함을 껐는데 콩이가 남았다');
    });

    await step('Z2', '켠 채로 콩이 상세 — 칩·까닭 한 줄, ···에 [쉬는 아이로 두기]만', () async {
      await tap(find.text(AppStrings.includeResting));
      await waitFor(find.text('콩이'));
      router.push('/pets/$kong');
      await waitFor(find.byKey(ScreenKeys.petDetail));
      await waitFor(find.text(AppStrings.restingAutoLine(6)));
      soft(has(find.text(AppStrings.restingBadge)), '상세에 쉬는 아이 칩이 없다');
      await shot('Z2-detail');
      await tap(p(AppStrings.more));
      await waitFor(find.text(AppStrings.markResting));
      soft(!has(find.text(AppStrings.unmarkResting)), '저절로 쉬는 아이에게 되돌리기가 있다');
      await shot('Z2-actions');
      await dismissSheet();
      await backToList();
      await tap(find.text(AppStrings.includeResting));
      await pumpFor(const Duration(seconds: 1));
    });

    await step('Z3', '예약 설정 — 스위치 끄면 콩이가 칩 없이, 12개월이면 나오고, 6개월이면 빠진다', () async {
      router.push('/settings/schedule');
      await waitFor(switchOf(AppStrings.revisitAutoRestLabel));
      await reveal(switchOf(AppStrings.revisitAutoRestLabel));
      await t.ensureVisible(switchOf(AppStrings.revisitAutoRestLabel));
      await shot('Z3-settings');
      await tap(switchOf(AppStrings.revisitAutoRestLabel));
      await pumpFor(const Duration(seconds: 1));
      soft(!t.widget<AppSwitch>(switchOf(AppStrings.revisitAutoRestLabel)).value, '스위치가 꺼지지 않았다');
      await backToList();
      soft(has(find.text('콩이')), '스위치를 껐는데 콩이가 목록에 없다');
      soft(!has(find.text(AppStrings.restingBadge)), '스위치를 껐는데 쉬는 아이 칩이 남았다');
      await shot('Z3-off');

      router.push('/settings/schedule');
      await waitFor(switchOf(AppStrings.revisitAutoRestLabel));
      await tap(switchOf(AppStrings.revisitAutoRestLabel));
      await pumpFor(const Duration(seconds: 1));
      await waitFor(find.text(AppStrings.monthsUnit(6)));
      await changeMonths(6, 12);
      await waitFor(find.text(AppStrings.monthsUnit(12)));
      await shot('Z3-12months');
      await backToList();
      soft(has(find.text('콩이')), '12개월인데 콩이가 빠졌다');
      soft(!has(find.text(AppStrings.restingBadge)), '12개월인데 쉬는 아이 칩이 있다');

      router.push('/settings/schedule');
      await waitFor(find.text(AppStrings.monthsUnit(12)));
      await changeMonths(12, 6);
      await waitFor(find.text(AppStrings.monthsUnit(6)));
      await backToList();
      soft(!has(find.text('콩이')), '6개월로 되돌렸는데 콩이가 남았다');
      await shot('Z3-6months');
    });

    await step('Z4', '두부 [쉬는 아이로 두기] → 고객 탭에서 빠짐 → [되돌리기] → 나온다', () async {
      router.push('/pets/$dubu');
      await waitFor(find.byKey(ScreenKeys.petDetail));
      await pumpFor(const Duration(seconds: 1));
      soft(!has(find.text(AppStrings.restingBadge)), '쉬지 않는 두부에 칩이 있다');
      await tap(p(AppStrings.more));
      await tap(find.text(AppStrings.markResting));
      await waitFor(find.text(AppStrings.markRestingConfirm));
      await shot('Z4-confirm');
      await tap(btn(AppStrings.markResting));
      await waitFor(find.text(AppStrings.restingBadge));
      await shot('Z4-marked');
      await backToList();
      soft(!has(find.text('두부')), '쉬게 둔 두부가 목록에 남았다');
      await tap(find.text(AppStrings.includeResting));
      await waitFor(find.text('두부'));
      router.push('/pets/$dubu');
      await waitFor(find.byKey(ScreenKeys.petDetail));
      await tap(p(AppStrings.more));
      await waitFor(find.text(AppStrings.unmarkResting));
      await shot('Z4-actions');
      await tap(find.text(AppStrings.unmarkResting));
      await pumpFor(const Duration(seconds: 1));
      soft(!has(find.text(AppStrings.restingBadge)), '되돌렸는데 칩이 남았다');
      await backToList();
      await tap(find.text(AppStrings.includeResting));
      await pumpFor(const Duration(seconds: 1));
      soft(has(find.text('두부')), '되돌린 두부가 목록에 없다');
      await shot('Z4-back');
    });

    await step('Z5', '예약 화면 아이 고르기에 콩이가 있다 → 내일 예약 → 고객 탭에 칩 없이 돌아온다', () async {
      final d = DateTime.now().add(const Duration(days: 1));
      final iso = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      router.push('/visits/new?date=$iso');
      await waitFor(find.byKey(ScreenKeys.registerVisit));
      await waitFor(find.text(AppStrings.reserveWhoTitle));
      final card = find.byWidgetPredicate(
        (w) => w is Pressable && (w.semanticLabel ?? '').startsWith('김민지 '),
      );
      await waitFor(card);
      await shot('Z5-pick');
      await tap(card);
      await waitFor(find.text(AppStrings.reserveWhenTitle));
      final kongPet = p('콩이');
      await waitFor(kongPet);
      if (t.widget<Pressable>(kongPet.first).selected != true) await tap(kongPet);
      await tap(p('14:00'));
      final save = btnWhere((l) => l.startsWith('예약 저장'));
      await waitEnabled(save);
      await shot('Z5-form');
      await tap(save);
      await closeBundle();
      await waitGone(find.byKey(ScreenKeys.registerVisit));
      await pumpFor(const Duration(seconds: 1));
      await backToListIfNeeded();
      await waitFor(find.text('콩이'));
      soft(!has(find.text(AppStrings.restingBadge)), '예약을 잡았는데 쉬는 아이 칩이 남았다');
      await shot('Z5-back');
    });

    final passed = results.where((r) => r.startsWith('PASS')).length;
    debugPrint('===== 결과 =====');
    for (final r in results) {
      debugPrint(r);
    }
    debugPrint('===== $passed/5 =====');
    expect(results.where((r) => r.startsWith('FAIL')), isEmpty);
  });
}

Future<void> backToListIfNeeded() async {
  if (!has(find.text(AppStrings.tabCustomers))) router.pop();
  await pumpFor(const Duration(milliseconds: 800));
}

Finder btnWhere(bool Function(String) f) =>
    find.byWidgetPredicate((w) => w is AppButton && f(w.label));

Future<void> waitEnabled(Finder f) async {
  final end = DateTime.now().add(const Duration(seconds: 20));
  while (true) {
    await t.pump(const Duration(milliseconds: 50));
    drain();
    if (f.evaluate().isNotEmpty && t.widget<AppButton>(f.first).onPressed != null) return;
    if (DateTime.now().isAfter(end)) throw TestFailure('눌러지지 않는다');
  }
}

Future<void> waitGone(Finder f) async {
  final end = DateTime.now().add(const Duration(seconds: 20));
  while (f.evaluate().isNotEmpty) {
    await t.pump(const Duration(milliseconds: 50));
    drain();
    if (DateTime.now().isAfter(end)) throw TestFailure('사라지지 않는다');
  }
}
