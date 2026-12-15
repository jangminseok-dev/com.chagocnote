import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/design/widgets/app_big_date.dart';
import 'package:chagocnote/design/widgets/app_fab.dart';
import 'package:chagocnote/features/customer/screens/family_card_view.dart';
import 'package:chagocnote/features/customer/screens/customer_list_tab.dart';
import 'package:chagocnote/features/sales/screens/sales_tab.dart';
import 'package:chagocnote/core/time/today_provider.dart';
import 'package:chagocnote/features/visit/screens/calendar_tab.dart';
import 'package:chagocnote/features/visit/screens/feed_view.dart';
import 'package:chagocnote/features/visit/state/calendar_selection.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/customer_fixtures.dart';
import '../../../support/customer_test_app.dart';
import '../../../support/fake_http_client_adapter.dart';
import '../../../support/visit_fixtures.dart';
import '../../../support/visit_test_backend.dart';

final _today = [todayProvider.overrideWithValue(DateTime(2026, 9, 22))];

/// 캘린더(월 요약·하루)와 고객 목록을 주는 가짜 서버.
CustomerTestSetup _setup() {
  final backend = VisitTestBackend({
    'POST /v1/shops/3/visits': (o, b) =>
        FakeResponse(statusCode: 201, data: savedJson([visitJson()])),
  });
  return CustomerTestSetup(backend.call, overrides: _today);
}

Future<void> _pumpHome(WidgetTester tester, CustomerTestSetup setup) async {
  await tester.pumpWidget(customerRouterApp(setup.container));
  await settle(tester);
}

void main() {
  testWidgets('홈은 캘린더 탭으로 열리고, 매장 이름은 매출 탭 머리에 보인다', (tester) async {
    final setup = _setup();
    addTearDown(setup.container.dispose);
    await _pumpHome(tester, setup);

    expect(find.byKey(ScreenKeys.home), findsOneWidget);
    expect(find.byType(CalendarTab), findsOneWidget);
    expect(find.text('September'), findsOneWidget);
    // 캘린더 탭은 자기 머리를 쓴다 — 큰 날짜 머리와 매장 이름은 없다.
    expect(find.byType(AppBigDate), findsNothing);
    expect(find.text('Hiss Haus'), findsNothing);

    await tester.tap(find.text(AppStrings.tabSales));
    await settle(tester);

    // 매출 탭도 자기 머리를 쓴다 — 매장 이름이 거기 있다.
    expect(find.byType(SalesTab), findsOneWidget);
    expect(find.text('Hiss Haus'), findsOneWidget);
    expect(find.byType(AppBigDate), findsNothing);
  });

  testWidgets('탭을 바꾸면 본문이 바뀐다', (tester) async {
    final setup = _setup();
    addTearDown(setup.container.dispose);
    await _pumpHome(tester, setup);

    await tester.tap(find.text(AppStrings.tabCustomers));
    await settle(tester);
    expect(find.byType(CalendarTab), findsNothing);
    expect(find.byType(CustomerListTab), findsOneWidget);
    expect(find.text('이수진 · ··5678'), findsOneWidget);

    await tester.tap(find.text(AppStrings.tabCalendar));
    await settle(tester);
    expect(find.byType(CalendarTab), findsOneWidget);
  });

  testWidgets('설정 버튼을 누르면 설정 화면으로 이동한다', (tester) async {
    final setup = _setup();
    addTearDown(setup.container.dispose);
    await _pumpHome(tester, setup);

    await tester.tap(find.bySemanticsLabel(AppStrings.settingsLabel));
    await settle(tester);

    expect(find.byKey(ScreenKeys.settings), findsOneWidget);
  });

  testWidgets('매출 탭에는 + 가 없다 — 다른 탭으로 가면 다시 있다', (tester) async {
    final setup = _setup();
    addTearDown(setup.container.dispose);
    useTallView(tester);
    await _pumpHome(tester, setup);
    expect(find.byType(AppFab), findsOneWidget);

    await tester.tap(find.text(AppStrings.tabSales));
    await settle(tester);
    expect(find.byType(AppFab), findsNothing);
    expect(find.bySemanticsLabel(AppStrings.addReservation), findsNothing);

    await tester.tap(find.text(AppStrings.tabCalendar));
    await settle(tester);
    expect(find.bySemanticsLabel(AppStrings.addReservation), findsOneWidget);
  });

  testWidgets('캘린더 탭의 + 는 고른 날로 예약 등록을 열고, 저장한 날을 고른다', (tester) async {
    final setup = _setup();
    addTearDown(setup.container.dispose);
    useTallView(tester);
    await _pumpHome(tester, setup);
    await tester.tap(find.bySemanticsLabel('9월 25일 금'));
    await settle(tester);

    await tester.tap(find.bySemanticsLabel(AppStrings.addReservation));
    await settle(tester);
    expect(find.byKey(ScreenKeys.registerVisit), findsOneWidget);
    await tester.tap(find.text('이수진 · 010-12··-5678'));
    await settle(tester);
    expect(find.bySemanticsLabel('9월 25일 금'), findsOneWidget);
    // 다음 달의 날에 저장하면 달력도 그달로 옮겨 간다.
    await tester.tap(find.bySemanticsLabel(AppStrings.nextWeek));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('10월 2일 금'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('14:00'));
    await settle(tester);
    await tester.tap(find.text(AppStrings.saveReservation('10월 2일 금 14:00')));
    await settle(tester);

    expect(find.byKey(ScreenKeys.registerVisit), findsNothing);
    expect(setup.container.read(selectedDateProvider), DateTime(2026, 10, 2));
    expect(find.text('October'), findsOneWidget);
    expect(find.text(AppStrings.dayHeading(2, 5)), findsOneWidget);
  });

  group('끝까지 굴리면 마지막 카드가 + 버튼과 탭 띠에 가려지지 않는다', () {
    // 아이폰처럼 아래 안전 영역이 있는 기기 — 탭 띠와 + 버튼이 그만큼 올라온다.
    void bottomInset(WidgetTester tester) {
      tester.view.padding = FakeViewPadding(
        bottom: 34 * tester.view.devicePixelRatio,
      );
      tester.view.viewPadding = tester.view.padding;
      addTearDown(tester.view.reset);
    }

    /// [item] 이 든 목록을 끝까지 굴린다.
    Future<void> scrollToEnd(WidgetTester tester, Finder item) async {
      final position = tester
          .state<ScrollableState>(
            find.ancestor(of: item.first, matching: find.byType(Scrollable)).first,
          )
          .position;
      position.jumpTo(position.maxScrollExtent);
      await settle(tester);
      expect(position.pixels, position.maxScrollExtent);
      expect(position.maxScrollExtent, greaterThan(0), reason: '굴릴 만큼 길어야 본다');
    }

    testWidgets('고객 탭 — 목록으로 볼 때도 격자로 볼 때도', (tester) async {
      bottomInset(tester);
      final backend = VisitTestBackend({
        'GET /v1/shops/3/customers': (o, b) => FakeResponse(
          statusCode: 200,
          data: pageJson(
            items: [
              for (var i = 1; i <= 12; i++)
                familyJson(
                  customerId: i,
                  name: '보호자$i',
                  pets: [
                    petSummaryJson(petId: i * 10, name: '아이$i'),
                    petSummaryJson(petId: i * 10 + 1, name: '동생$i'),
                  ],
                ),
            ],
          ),
        ),
      });
      final setup = CustomerTestSetup(backend.call, overrides: _today);
      addTearDown(setup.container.dispose);
      await _pumpHome(tester, setup);
      await tester.tap(find.text(AppStrings.tabCustomers));
      await settle(tester);

      for (final view in [AppStrings.viewAsList, AppStrings.viewAsGrid]) {
        await tester.tap(find.bySemanticsLabel(view));
        await settle(tester);
        await scrollToEnd(tester, find.byType(FamilyCardView));

        final fab = tester.getRect(find.byType(AppFab));
        final last = tester.getRect(find.byType(FamilyCardView).last);
        expect(find.text('동생12'), findsOneWidget);
        expect(last.bottom, lessThanOrEqualTo(fab.top), reason: view);
      }
    });

    testWidgets('캘린더 탭을 피드로 볼 때', (tester) async {
      bottomInset(tester);
      final backend = VisitTestBackend({
        'GET /v1/shops/3/visits/feed': (o, b) => FakeResponse(
          statusCode: 200,
          data: feedJson(
            items: [
              for (var i = 1; i <= 6; i++)
                feedItemJson(visitId: 100 + i, careNote: '메모 $i'),
            ],
          ),
        ),
      });
      final setup = CustomerTestSetup(backend.call, overrides: _today);
      addTearDown(setup.container.dispose);
      await _pumpHome(tester, setup);
      await tester.tap(find.bySemanticsLabel(AppStrings.viewAsFeed));
      await settle(tester);
      await scrollToEnd(tester, find.byType(FeedCard));

      final fab = tester.getRect(find.byType(AppFab));
      final last = tester.getRect(find.byType(FeedCard).last);
      expect(find.text('메모 6'), findsOneWidget);
      expect(last.bottom, lessThanOrEqualTo(fab.top));
    });
  });
}
