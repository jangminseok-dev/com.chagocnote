// 보이게 만들기 — 시연용 매장(tool/seed_demo_shop.py)에 사장으로 들어가 주요 화면을 스크린샷으로 남긴다.
// 화면 비교 이미지(골든)와 달리 실제 글꼴과 채워진 자료로 보려는 것이다. 확인은 "그 화면이 열렸는가"뿐이고
// 그림은 사람이 본다. 흐름 22개(tool/run_flows.sh)에 넣지 않는다 — tool/shoot_demo_screens.sh 가 돌린다.
//
// 준비(저장소 루트에서): python3 app/tool/seed_demo_shop.py → 마지막 줄의 --dart-define 들(실행마다 새 매장).
// 실행(app/ 에서): tool/shoot_demo_screens.sh — 그림은 app/build/screens/demo/ 에 남는다.

import 'package:chagocnote/app.dart';
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/design/bridge/glass_setup.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'flow_kit.dart';

const ownerName = String.fromEnvironment('OWNER');
const petId = int.fromEnvironment('PET_ID');
const trainingPetId = int.fromEnvironment('TRAINING_PET_ID');
const visitDone = int.fromEnvironment('VISIT_DONE');
const visitUnsent = int.fromEnvironment('VISIT_UNSENT');
const visitProgress = int.fromEnvironment('VISIT_PROGRESS');
const programId = int.fromEnvironment('PROGRAM_ID');

String isoDay(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// 사진이 그려질 시간을 두고 찍는다.
Future<void> snap(String name) async {
  await waitForTransition();
  await pumpFor(const Duration(seconds: 2));
  await shot(name);
}

/// 보이는 세로 목록 가운데 가장 큰 것(화면의 본문)을 [dy] 만큼 내린다. 글 칸도 세로로 굴러가는 것이라 크기로 고른다.
Future<void> scrollDown(double dy) async {
  ScrollableState? body;
  var tallest = 0.0;
  final scrollables = {
    ...find.byType(Scrollable).hitTestable().evaluate(),
    // 가운데가 떠 있는 카드에 가린 목록(달력)도 잡는다 — 윗부분으로 한 번 더 본다.
    ...find.byType(Scrollable).hitTestable(at: const Alignment(0, -0.8)).evaluate(),
  };
  for (final e in scrollables) {
    final state = (e as StatefulElement).state as ScrollableState;
    if (state.widget.axisDirection != AxisDirection.down) continue;
    final height = e.size?.height ?? 0;
    if (height > tallest) {
      tallest = height;
      body = state;
    }
  }
  if (body == null) return;
  final position = body.position;
  position.jumpTo((position.pixels + dy).clamp(0, position.maxScrollExtent));
  await pumpFor(const Duration(milliseconds: 600));
}

/// 본문을 끝까지 내린다 — 내리면 다음 쪽을 읽어 더 길어지는 목록이 있어 몇 번 되풀이한다.
Future<void> scrollToEnd() async {
  for (var i = 0; i < 6; i++) {
    await scrollDown(100000);
    await pumpFor(const Duration(milliseconds: 600));
  }
}

Future<void> home() async {
  router.go('/home');
  await waitFor(find.byKey(ScreenKeys.home));
  await pumpFor(const Duration(milliseconds: 500));
}

void main() {
  binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('시연용 매장의 주요 화면', timeout: const Timeout(Duration(minutes: 10)), (tester) async {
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

    await step('D1', '홈 — 피드와 달력', () async {
      await home();
      await tap(find.text(AppStrings.tabCalendar));
      if (p(AppStrings.viewAsFeed).evaluate().isNotEmpty) await tap(p(AppStrings.viewAsFeed));
      await snap('01-home-feed');
      await scrollDown(700);
      await snap('02-home-feed-more');
      await tap(p(AppStrings.viewAsCalendar));
      await snap('03-home-calendar');
    });

    await step('D2', '하루 목록 — 오늘', () async {
      await home();
      router.push('/visits/day/${isoDay(DateTime.now())}');
      await waitFor(find.byKey(ScreenKeys.day));
      await snap('04-day');
    });

    await step('D3', '방문 상세 — 다 끝난 방문·남은 일이 있는 방문·미용 중(교육)', () async {
      await openVisit(visitDone);
      await snap('05-visit-done');
      await scrollDown(700);
      await snap('06-visit-done-more');
      await openVisit(visitUnsent);
      await snap('07-visit-remaining');
      await openVisit(visitProgress);
      await snap('08-visit-in-progress');
    });

    await step('D4', '기록 화면 — 교육 부분이 있는 기록', () async {
      await home();
      router.push('/visits/$visitProgress/record');
      await waitFor(find.byKey(ScreenKeys.visitRecord));
      await snap('09-record');
      await scrollDown(900);
      await snap('10-record-training');
    });

    await step('D5', '알림장 미리 보기', () async {
      await home();
      router.push('/visits/$visitUnsent/report');
      await waitFor(find.byKey(ScreenKeys.reportPreview));
      await snap('11-report-preview');
    });

    await step('D6', '고객 목록', () async {
      await home();
      await tap(find.text(AppStrings.tabCustomers));
      await snap('12-customers');
    });

    await step('D7', '반려동물 상세 — 기본·보호자·기록', () async {
      await home();
      router.push('/pets/$petId');
      await waitFor(find.byKey(ScreenKeys.petDetail));
      await snap('13-pet-basic');
      await tap(find.text(AppStrings.petTabOwner));
      await snap('14-pet-owner');
      await tap(find.text(AppStrings.petTabRecords));
      await snap('15-pet-records');
      await home();
      router.push('/pets/$trainingPetId?tab=records');
      await waitFor(find.byKey(ScreenKeys.petDetail));
      await snap('16-pet-records-training');
    });

    await step('D8', '교육 프로그램', () async {
      await home();
      router.push('/training-programs/$programId');
      await pumpFor(const Duration(seconds: 1));
      await snap('17-program');
    });

    await step('D9', '매출 탭', () async {
      await home();
      await tap(find.text(AppStrings.tabSales));
      await snap('18-sales');
      await scrollDown(700);
      await snap('19-sales-more');
    });

    await step('D10', '다시 올 때가 된 아이', () async {
      await home();
      router.push('/revisits?bucket=due');
      await pumpFor(const Duration(seconds: 1));
      await snap('20-revisits');
    });

    await step('D11', '끝까지 굴렸을 때 — + 버튼과 아래 탭 띠에 가리는 것이 있는가', () async {
      await home();
      await tap(find.text(AppStrings.tabCalendar));
      if (p(AppStrings.viewAsFeed).evaluate().isNotEmpty) await tap(p(AppStrings.viewAsFeed));
      await scrollToEnd();
      await snap('21-end-feed');
      await tap(p(AppStrings.viewAsCalendar));
      await scrollToEnd();
      await snap('22-end-calendar');
      await tap(find.text(AppStrings.tabCustomers));
      await scrollToEnd();
      await snap('23-end-customers');
      await tap(find.text(AppStrings.tabSales));
      await scrollToEnd();
      await snap('24-end-sales');
      router.push('/visits/day/${isoDay(DateTime.now())}');
      await waitFor(find.byKey(ScreenKeys.day));
      await scrollToEnd();
      await snap('25-end-day');
    });

    await step('D12', '금액을 적는 칸 — 기록 화면과 하루 마무리', () async {
      await home();
      router.push('/visits/$visitDone/record');
      await waitFor(find.byKey(ScreenKeys.visitRecord));
      await scrollDown(520);
      await snap('26-record-amounts');
      await home();
      // 결제를 적지 않은 완료는 어제의 것이다(시연 매장의 오늘은 보여 드리기용으로 다 적혀 있다).
      router.push('/days/${isoDay(DateTime.now().subtract(const Duration(days: 1)))}/wrap-up?kind=unpaid');
      await waitFor(find.byKey(const ValueKey('wrap-up-total')));
      // 가짜 금액을 적어 본다 — 저장하지 않는다.
      await t.enterText(find.byKey(const ValueKey('wrap-up-total')), '1234567');
      await snap('27-wrap-up-total');
    });

    for (final r in results) {
      debugPrint(r);
    }
    expect(results.where((r) => r.startsWith('FAIL')), isEmpty);
  });
}
