// ⑭-2 완료 기준 — 실제 백엔드에 붙은 앱을 시뮬레이터에서 조작해 반복 예약을 잡고(회차 하나 빼기), 둘째 회차부터 `이후 전부`
// 옮기다 걸린 회차를 빼고 옮기고, 지난 회차로 시작한 묶음의 마지막 회차를 마쳐 같은 조건으로 이어 잡는지 확인한다.
// 도구는 `flow_kit.dart`. 보낼 글은 찍지 않는다 — 줄의 수만 본다.
//
// 준비(infra/ 에서): bash ../app/tool/prepare_repeat_flow.sh → 마지막 줄의 --dart-define 들(실행마다 새로).
//   에뮬레이터는 `adb reverse tcp:8080 tcp:8080`·`tcp:9010`.
// 실행(app/ 에서):
//   SHOTS_DIR=... flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/repeat_flow_test.dart -d <기기> \
//     --dart-define=APP_ENV=dev --dart-define=API_BASE_URL=http://127.0.0.1:8080 <준비의 --dart-define 들>

import 'package:chagocnote/app.dart';
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/core/time/shop_time.dart';
import 'package:chagocnote/design/bridge/glass_setup.dart';
import 'package:chagocnote/features/visit/screens/repeat_section.dart';
import 'package:chagocnote/features/visit/screens/visit_series_screen.dart';
import 'package:chagocnote/features/visit/state/repeat_rules.dart';
import 'package:chagocnote/features/visit/state/visit_prefill.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'flow_kit.dart';

const ownerName = String.fromEnvironment('OWNER');
const kim = int.fromEnvironment('KIM');
const kong = int.fromEnvironment('KONG');

/// 콩이의 첫 회차 날(서울) — `2026-12-21` 꼴.
const first = String.fromEnvironment('FIRST');
const boriLast = int.fromEnvironment('BORI_LAST');

final today = DateTime.now();
DateTime occurrence(int index, {int hour = 11}) {
  final d = DateTime.parse(first).add(Duration(days: 7 * (index - 1)));
  return DateTime(d.year, d.month, d.day, hour);
}

String when(int index, {int hour = 11}) => slotLabel(occurrence(index, hour: hour), today);

/// 그 회차 줄의 [빼기].
Finder skipOf(String label) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(Row)).first,
  matching: find.text(AppStrings.repeatSkip),
);

/// 보낼 것 시트의 글 칸들에서 회차처럼 보이는 줄(날짜와 시각이 든 줄)의 수 — 글은 찍지 않는다.
int slotLinesInSheet() {
  var lines = 0;
  for (final field in find.byType(TextField).evaluate()) {
    final text = (field.widget as TextField).controller?.text ?? '';
    lines += text.split('\n').where((l) => l.contains('월') && l.contains(':')).length;
  }
  return lines;
}

void main() {
  binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('⑭-2 완료 기준', timeout: const Timeout(Duration(minutes: 10)), (tester) async {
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

    await step('P1', '반복으로 잡기 — 1주마다 6번, 셋째 회차를 빼고 5번 예약하기, 보낼 글에 회차 다섯', () async {
      router.go('/home');
      await pumpFor(const Duration(milliseconds: 500));
      router.push(
        '/visits/new',
        extra: VisitPrefill(customerId: kim, date: DateTime.parse(first), at: '11:00', petIds: {kong}),
      );
      await waitFor(find.byKey(RepeatLine.lineKey));
      soft(find.text(AppStrings.repeatOff).evaluate().isNotEmpty, '반복 줄이 처음에 안 함이 아니다');
      await tap(find.byKey(RepeatLine.lineKey));
      await waitFor(btn(AppStrings.repeatApply));
      soft(find.text(AppStrings.repeatBasisShop).evaluate().isNotEmpty, '매장 기본 간격의 근거 줄이 없다');
      await shot('P1-sheet');
      while (find.text(AppStrings.repeatEvery(1)).evaluate().isEmpty) {
        await tap(find.bySemanticsLabel(AppStrings.repeatShorter));
      }
      soft(find.text(AppStrings.repeatTimes(6)).evaluate().isNotEmpty, '횟수 기본값이 6번이 아니다');
      await tap(btn(AppStrings.repeatApply));
      await waitFor(find.text(when(6)));
      await shot('P1-list');
      await tap(skipOf(when(3)));
      await waitFor(btn(AppStrings.repeatSave(5)));
      soft(find.text(AppStrings.startNow).evaluate().isEmpty, '반복인데 지금 시작이 있다');
      await shot('P1-skipped');
      await tap(btn(AppStrings.repeatSave(5)));
      await waitFor(find.text(AppStrings.bundleSheetTitle));
      final lines = slotLinesInSheet();
      note('보낼 글의 회차 줄 $lines');
      soft(lines >= 5, '보낼 글에 회차 다섯이 없다($lines)');
      await shot('P1-bundle');
      await tap(find.text(AppStrings.bundleLater));
      await waitGone(find.byKey(ScreenKeys.registerVisit));
    });

    await step('P2', '둘째 회차의 상세 — 반복 예약, 1주마다, 5번 중 2번째', () async {
      router.go('/home');
      await pumpFor(const Duration(milliseconds: 500));
      router.push('/visits/day/${isoDay(occurrence(2))}');
      await waitFor(find.byKey(ScreenKeys.day));
      await tap(find.text('콩이'));
      await waitFor(find.byKey(VisitSeriesRow.rowKey));
      soft(find.text(AppStrings.seriesLine(1, 2, 5)).evaluate().isNotEmpty, '묶음 줄이 5번 중 2번째가 아니다');
      await shot('P2-detail');
    });

    await step('P3', '13시로 이후 전부 옮기기 — 넷째 회차가 걸려 그 회차만 빼고 옮기고, 바뀐 예약 안내가 뜬다', () async {
      await tap(p(AppStrings.more));
      await tap(find.text(AppStrings.edit));
      await waitFor(find.byKey(ScreenKeys.visitEdit));
      await tap(find.bySemanticsLabel('13:00'));
      await tap(btn(AppStrings.save));
      await waitFor(btn(AppStrings.seriesFollowing));
      await shot('P3-scope');
      await tap(btn(AppStrings.seriesFollowing));
      await waitFor(find.text(AppStrings.seriesConflictTitle));
      soft(find.text(when(4, hour: 13)).evaluate().isNotEmpty, '걸린 회차의 옮겨 갈 날짜가 없다');
      soft(find.text(AppStrings.seriesConflictTaken).evaluate().isNotEmpty, '걸린 까닭이 이미 예약이 아니다');
      await shot('P3-conflict');
      await tap(btn(AppStrings.seriesSkipOne));
      await waitFor(find.text(AppStrings.bundlePartSeriesChange));
      note('바뀐 예약 안내의 회차 줄 ${slotLinesInSheet()}');
      await shot('P3-notice');
      await tap(find.text(AppStrings.bundleLater));
      await waitFor(find.byKey(ScreenKeys.visitDetail));
      await waitGone(find.byKey(ScreenKeys.visitEdit));
    });

    await step('P4', '묶음 목록 — 둘째·다섯째·여섯째는 13시, 넷째는 11시에 남았다', () async {
      await tap(find.byKey(VisitSeriesRow.rowKey));
      await waitFor(find.byKey(ScreenKeys.visitSeries));
      await waitFor(find.text(when(1)));
      for (final (index, hour) in [(2, 13), (4, 11), (5, 13), (6, 13)]) {
        soft(find.text(when(index, hour: hour)).evaluate().isNotEmpty, '$index번째 회차가 $hour시가 아니다');
      }
      soft(find.text(when(3)).evaluate().isEmpty, '뺀 셋째 회차가 있다');
      await shot('P4-series');
    });

    await step('P5', '보리의 마지막 회차를 시작·완료 → 같은 조건으로 6번 더 잡기 → 회차 목록이 찬 등록 → 6번 예약하기', () async {
      await openVisit(boriLast);
      await waitFor(find.byKey(VisitSeriesRow.rowKey));
      soft(find.text(AppStrings.seriesLine(1, 3, 3)).evaluate().isNotEmpty, '묶음 줄이 3번 중 3번째가 아니다');
      await tap(btn(AppStrings.actionStart));
      await waitFor(btn(AppStrings.actionComplete));
      await tap(btn(AppStrings.actionComplete));
      await waitFor(find.byKey(ScreenKeys.visitRecord));
      await tap(btn(AppStrings.completeWithoutRecord));
      await waitFor(btn(AppStrings.continueSeries(6)));
      final next = today.add(const Duration(days: 7));
      final from = slotLabel(DateTime(next.year, next.month, next.day, 11), today);
      soft(find.text(AppStrings.continueSeriesNote(1, from)).evaluate().isNotEmpty, '이어 잡기 아래의 간격과 첫 날짜가 다르다');
      await shot('P5-complete');
      await tap(btn(AppStrings.continueSeries(6)));
      await waitFor(find.byKey(ScreenKeys.registerVisit));
      // 반복 줄은 위에, 회차 목록과 저장 단추는 아래에 있다 — 아래는 굴려야 그려진다.
      await waitFor(find.byKey(RepeatLine.lineKey));
      soft(find.text(AppStrings.repeatValue(1, 6)).evaluate().isNotEmpty, '반복 줄이 1주마다, 6번이 아니다');
      await reveal(find.text(from));
      await reveal(btn(AppStrings.repeatSave(6)));
      await shot('P5-register');
      await tap(btn(AppStrings.repeatSave(6)));
      await closeBundle();
      await waitGone(find.byKey(ScreenKeys.registerVisit));
    });

    debugPrint('===== 결과 =====');
    for (final r in results) {
      debugPrint(r);
    }
    expect(results.where((r) => r.startsWith('FAIL')), isEmpty);
  });
}
