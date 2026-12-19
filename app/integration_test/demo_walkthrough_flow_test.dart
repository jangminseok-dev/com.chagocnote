// 사장님께 보여 드리기 — 쪽지(.superpowers/demo/보여드릴-순서.md)의 순서를 시연 매장(tool/seed_demo_shop.py)에서
// 그대로 눌러 본다. 아침에 달력과 어제 남은 일 → 다시 올 때가 된 아이 → 오늘 하루 → 초코 시작 → 사진·기록 → 완료 →
// 알림장 보내기 → (흐름이 끝난 뒤 보호자 웹) → 다음 예약(반복, 보호자만) → 하루 마무리 → 매출 → 설정의 말 → 보호자 연결 → 공유 시트.
//
// 확인은 "그 화면이 열렸고 다음으로 갈 수 있는가"이고, 그림은 사람이 본다. 그림은 앱 안에서 찍지 않고
// `SNAP <이름>` 줄을 찍으면 tool/demo_snaps.py 가 시뮬레이터 화면 그대로 찍는다(공유 시트·Safari 까지 담긴다).
// 사진 고르기는 그린 그림 두 장으로 바꿔 끼운다(보여 드릴 때는 시뮬레이터 앨범의 사진을 고른다).
// 음성 입력과 손에 쥔 느낌은 흐름으로 볼 수 없다 — 쪽지의 "직접 볼 것"에 있다.
//
// 실행: tool/run_flows.sh demo_walkthrough (준비 tool/prepare_demo_flow.sh, 그림은 .superpowers/demo/screens/).

import 'package:chagocnote/app.dart';
import 'package:chagocnote/core/proxy/media_picker.dart';
import 'package:chagocnote/core/proxy/share_sheet.dart';
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/design/bridge/glass_setup.dart';
import 'package:chagocnote/design/widgets/app_button.dart';
import 'package:chagocnote/features/visit/screens/repeat_section.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'flow_kit.dart';

const ownerName = String.fromEnvironment('OWNER');
const petId = int.fromEnvironment('PET_ID');
const seniorVisit = int.fromEnvironment('SENIOR_VISIT');

String isoDay(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime get today => DateTime.now();
DateTime get yesterday => DateTime.now().subtract(const Duration(days: 1));

/// 앨범 대신 — 부를 때마다 그린 그림 두 장.
class TwoPhotos implements MediaPicker {
  var made = 0;

  Future<String> _make() => makePhoto('demo-$made', made++);

  @override
  Future<List<String>> pickPhotos({required int limit}) async => [await _make(), await _make()];

  @override
  Future<String?> pickVideo() async => null;

  @override
  Future<String?> takeVideo({required int maxSeconds}) async => null;

  @override
  Future<String?> takePhoto() => _make();
}

/// 공유 시트 자리 — 마지막 단계에서만 실제 시트를 띄운다(띄운 시트는 흐름이 닫을 수 없어 뒤 그림을 가린다).
class DemoShareSheet implements ShareSheet {
  var count = 0;
  var real = false;
  final _channel = ChannelShareSheet();

  @override
  Future<void> shareText(String text, {required Rect origin}) async {
    count++;
    if (real) await _channel.shareText(text, origin: origin);
  }
}

/// 시뮬레이터 화면을 찍게 한다 — 자리를 잡을 시간을 두고 줄을 찍은 뒤, 찍는 동안 기다린다.
Future<void> snap(String name) async {
  await waitForTransition();
  await pumpFor(const Duration(milliseconds: 1500));
  debugPrint('SNAP $name');
  await pumpFor(const Duration(milliseconds: 2500));
}

Future<void> home() async {
  router.go('/home');
  await waitFor(find.byKey(ScreenKeys.home));
  await pumpFor(const Duration(milliseconds: 500));
}

Future<void> openDay(DateTime day) async {
  await home();
  router.push('/visits/day/${isoDay(day)}');
  await waitFor(find.byKey(ScreenKeys.day));
  await pumpFor(const Duration(seconds: 1));
}

/// 지금 화면의 가장 큰 세로 목록을 [dy] 만큼 내린다.
Future<void> scrollDown(double dy) async {
  ScrollableState? body;
  var tallest = 0.0;
  for (final e in find.byType(Scrollable).hitTestable().evaluate()) {
    final state = (e as StatefulElement).state as ScrollableState;
    if (state.widget.axisDirection != AxisDirection.down) continue;
    final height = e.size?.height ?? 0;
    if (height > tallest) {
      tallest = height;
      body = state;
    }
  }
  if (body == null) return;
  body.position.jumpTo((body.position.pixels + dy).clamp(0, body.position.maxScrollExtent));
  await pumpFor(const Duration(milliseconds: 600));
}

/// 찾아서 화면에 올린다(목록 아래에 있으면 굴린다).
Future<void> bringUp(Finder f) async {
  await reveal(f);
  await t.ensureVisible(f.first);
  await pumpFor(const Duration(milliseconds: 500));
}

/// 'N번 예약하기' 단추(반복의 횟수는 매장의 기본값을 따른다).
Finder repeatSaveButton() => find.byWidgetPredicate(
  (w) => w is AppButton && w.label.endsWith('번 예약하기'),
);

void main() {
  binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('사장님께 보여 드리는 순서', timeout: const Timeout(Duration(minutes: 12)), (tester) async {
    t = tester;
    final share = DemoShareSheet();
    await initializeGlass();
    await t.pumpWidget(
      buildRoot(
        overrides: [
          mediaPickerProvider.overrideWithValue(TwoPhotos()),
          shareSheetProvider.overrideWithValue(share),
        ],
      ),
    );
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

    await step('1', '아침 — 달력의 오늘과 다시 올 때가 된 아이', () async {
      await home();
      await tap(find.text(AppStrings.tabCalendar));
      if (p(AppStrings.viewAsCalendar).evaluate().isNotEmpty) await tap(p(AppStrings.viewAsCalendar));
      await snap('01-calendar');
      soft(find.text(AppStrings.revisitBanner(2)).evaluate().isNotEmpty, '"다시 올 때가 된 아이 2" 줄이 없다');
    });

    await step('2', '어제 하루 — 정리 안 됨, 결제 안 적음, 알림장 안 보냄', () async {
      await openDay(yesterday);
      await snap('02-yesterday');
      soft(find.text(AppStrings.markUnresolved).evaluate().isNotEmpty, '"정리 안 됨"이 없다');
      soft(find.text(AppStrings.remainingUnpaid(1)).evaluate().isNotEmpty, '"결제 안 적음 1"이 없다');
    });

    await step('3', '다시 올 때가 된 아이 — 지남과 곧', () async {
      await home();
      await tap(find.text(AppStrings.tabCalendar));
      await tap(find.text(AppStrings.revisitBanner(2)));
      await waitFor(find.text(AppStrings.revisitsDueTab(1)));
      await snap('03-revisits-due');
      await tap(find.text(AppStrings.revisitsSoonTab(1)));
      await snap('04-revisits-soon');
    });

    await step('4', '오늘 하루 — 넷(완료, 미용 중, 예약 둘)', () async {
      await openDay(today);
      await snap('05-today');
      // 가족은 한 줄에 "콩이, 두부"로 묶여 보인다.
      for (final name in ['콩이, 두부', '모찌', '초코', '보리']) {
        soft(find.text(name).evaluate().isNotEmpty, '오늘 목록에 $name 이 없다');
      }
    });

    await step('5', '초코 — 확인할 것을 보고 시작', () async {
      await tap(find.text('초코'));
      await waitFor(find.byKey(ScreenKeys.visitDetail));
      await snap('06-chocho-detail');
      soft(find.text(AppStrings.checksTitle).evaluate().isNotEmpty, '"확인할 것"이 없다');
      await tap(btn(AppStrings.actionStart));
      await waitFor(btn(AppStrings.actionComplete));
      await snap('07-chocho-started');
    });

    await step('6', '사진 — 사진 추가에서 고르기', () async {
      await tap(p(AppStrings.addPhoto));
      await snap('08-add-photo');
      await tap(btn(AppStrings.pickFromAlbum));
      await waitFor(p('전 사진 2'), timeout: const Duration(seconds: 90));
      await snap('09-photos');
    });

    await step('7', '완료 — 기록 화면(보호자에게 전할 말, 마이크, 결제) → 완료하기 → 다음 예약 시트', () async {
      await tap(btn(AppStrings.actionComplete));
      await waitFor(find.byKey(ScreenKeys.visitRecord));
      await snap('10-record');
      await enter('careNote', '목욕하는 동안 얌전했어요. 심장 약은 평소처럼 먹이시면 돼요.');
      await tap(p(AppStrings.paymentCard));
      await snap('10b-record-filled');
      await tap(btn(AppStrings.completeWithRecord));
      await waitFor(find.text(AppStrings.completeTitle));
      await waitCompleteDraft();
      await snap('11-complete-sheet');
      await closeCompleteSheet();
    });

    await step('8', '알림장 — 미리 보기 → 보내기', () async {
      await openVisit(seniorVisit);
      await tap(btn(AppStrings.reportStart));
      await waitFor(find.byKey(ScreenKeys.reportPreview));
      await snap('12-report-preview');
      await tap(btn(AppStrings.reportSend));
      await waitFor(btn(AppStrings.reportShareAgain));
      soft(share.count == 1, '공유 시트가 한 번 불리지 않았다(${share.count})');
      await snap('13-report-sent');
      // 보호자가 받는 모습은 흐름이 끝난 뒤 Safari 로 찍는다(tool/demo_snaps.py).
      debugPrint('WEB 14-web-report');
    });

    await step('9', '다음 예약 — 더 보기 → 다음 예약 잡기 → 반복', () async {
      await openVisit(seniorVisit);
      await tap(p(AppStrings.more));
      await snap('15-more-sheet');
      soft(find.text(AppStrings.reportRevoke).evaluate().isNotEmpty, '더 보기에 "링크 끊기"가 없다');
      await tap(find.text(AppStrings.actionNextReservation));
      await waitFor(find.byKey(RepeatLine.lineKey));
      await snap('16-next-booking');
      soft(find.text(AppStrings.ownerOnly).evaluate().isNotEmpty, '예약 화면에 "보호자만"이 없다');
      await tap(find.byKey(RepeatLine.lineKey));
      await waitFor(btn(AppStrings.repeatApply));
      await snap('17-repeat-sheet');
      await tap(btn(AppStrings.repeatApply));
      // 회차 목록이 저장 단추 위에 붙어 화면 아래로 길어진다 — 단추까지 굴린다.
      await bringUp(repeatSaveButton());
      await snap('18-repeat-list');
      await tap(repeatSaveButton());
      await waitFor(find.text(AppStrings.bundleSheetTitle), timeout: const Duration(seconds: 30));
      await snap('19-bundle');
      await tap(find.text(AppStrings.bundleLater));
    });

    await step('10', '하루 마무리 — 어제 남은 것을 한 장씩', () async {
      await openDay(yesterday);
      await tap(find.text(AppStrings.remainingUnpaid(1)));
      await waitFor(find.byKey(ScreenKeys.wrapUp));
      await snap('20-wrap-up');
      await tap(btn(AppStrings.wrapUpSkip));
      await snap('20b-wrap-up-next');
      await tap(btn(AppStrings.wrapUpSkip));
      await snap('20c-wrap-up-next');
    });

    await step('11', '오늘 하루 — 초코를 끝낸 뒤', () async {
      await openDay(today);
      await snap('21-today-after');
    });

    await step('12', '매출 탭', () async {
      await home();
      await tap(find.text(AppStrings.tabSales));
      await snap('22-sales');
      await scrollDown(700);
      await snap('23-sales-more');
    });

    await step('13', '설정의 일정 — 다시 올 때(쉬는 아이, 손질, 남은 일)', () async {
      await home();
      await tap(p(AppStrings.settingsLabel));
      await waitFor(find.byKey(ScreenKeys.settings));
      await tap(p(AppStrings.settingsSchedule));
      await pumpFor(const Duration(seconds: 1));
      await bringUp(find.text(AppStrings.revisitMinGapLabel));
      await snap('24-settings-revisit');
      await bringUp(find.text(AppStrings.revisitAutoRestLabel));
      await snap('24b-settings-resting');
    });

    await step('14', '콩이의 보호자 탭 — 보호자 계정 연결과 연결 끊기', () async {
      await home();
      router.push('/pets/$petId');
      await waitFor(find.byKey(ScreenKeys.petDetail));
      await tap(find.text(AppStrings.petTabOwner));
      await bringUp(p(AppStrings.guardianLinkMore));
      await snap('25-guardian-link');
      await tap(p(AppStrings.guardianLinkMore));
      await waitFor(find.text(AppStrings.endGuardianLink));
      await snap('26-guardian-link-end');
      Navigator.of(t.element(find.text(AppStrings.endGuardianLink))).pop();
      await pumpFor(const Duration(milliseconds: 500));
    });

    // 마지막 — 실제 공유 시트를 띄운다(띄운 시트는 흐름이 닫지 못해 뒤 그림을 가리므로 끝에 둔다).
    await step('15', '공유 시트 — 초코의 알림장 [다시 공유]', () async {
      await openVisit(seniorVisit);
      share.real = true;
      await tap(btn(AppStrings.reportShareAgain));
      await pumpFor(const Duration(seconds: 6));
      await snap('13b-share-sheet');
      soft(share.count == 2, '공유 시트가 불리지 않았다(${share.count})');
    });

    for (final r in results) {
      debugPrint(r);
    }
    expect(results.where((r) => r.startsWith('FAIL')), isEmpty);
  });
}
