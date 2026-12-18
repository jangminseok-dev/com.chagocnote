// 반복 예약의 취소(⑭-2) — 이 예약만 / 이후 전부, 가족 고르기, 취소 안내.
import 'package:chagocnote/core/time/today_provider.dart';
import 'package:chagocnote/design/widgets/app_button.dart';
import 'package:chagocnote/features/visit/screens/send_bundle_sheet.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/customer_test_app.dart';
import '../../../support/fake_http_client_adapter.dart';
import '../../../support/visit_fixtures.dart';
import '../../../support/visit_test_backend.dart';

final _today = [todayProvider.overrideWithValue(DateTime(2026, 10, 2))];

/// 방문 101(두부). [series] 면 반복 예약이고 [withBori] 면 같은 회차에 보리(102)가 있다.
class _Server {
  _Server({this.series = true, this.withBori = false, this.detailFails = false, this.notice = const []});

  final bool series;
  final bool withBori;
  final bool detailFails;
  final List<Map<String, dynamic>> notice;
  final transitions = <Map<String, dynamic>>[];

  Map<String, dynamic> _detail() => visitDetailJson(
    visit: visitJson(),
    group: [if (withBori) visitJson(visitId: 102, pet: visitPetJson(petId: 12, name: '보리'))],
    series: series ? seriesBriefJson() : null,
  );

  VisitTestBackend backend() => VisitTestBackend({
    'GET /v1/shops/3/visits/101': (o, b) => detailFails
        ? const FakeResponse(statusCode: 500, data: {'code': 'INTERNAL', 'message': 'x'})
        : FakeResponse(statusCode: 200, data: _detail()),
    'POST /v1/shops/3/visits/transitions': (o, body) {
      transitions.add(bodyOf(body));
      return FakeResponse(
        statusCode: 200,
        data: {
          'visits': [visitJson(status: 'canceled')],
          'notice': notice,
        },
      );
    },
    'GET /v1/shops/3/days/2026-10-02/wrap-up': (o, b) => FakeResponse(
      statusCode: 200,
      data: wrapUpJson(
        cards: [
          if (transitions.isEmpty) wrapUpCardJson(kind: 'unresolved', visit: visitJson(status: 'reserved')),
        ],
      ),
    ),
  });
}

Future<void> _open(WidgetTester tester, _Server server, String path) async {
  final setup = CustomerTestSetup(server.backend().call, overrides: _today);
  addTearDown(setup.container.dispose);
  useTallView(tester, height: 1400);
  await pushOnHome<Object?>(tester, setup, path);
}

Finder _button(String label) => find.byWidgetPredicate((w) => w is AppButton && w.label == label);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.tap(finder.first);
  await settle(tester);
}

void main() {
  testWidgets('상세에서 반복 예약을 취소하면 범위를 먼저 묻고, 이 예약만이면 지금과 같은 바디다', (tester) async {
    final server = _Server();
    await _open(tester, server, '/visits/101');
    await _tap(tester, _button(AppStrings.actionCancelVisit));
    expect(find.text(AppStrings.seriesCancelQuestion), findsOneWidget);
    expect(find.text(AppStrings.seriesCancelNote), findsOneWidget);
    expect(find.text(AppStrings.cancelReasonTitle), findsNothing);

    await _tap(tester, _button(AppStrings.seriesThisOnly));
    expect(find.text(AppStrings.cancelReasonTitle), findsOneWidget);
    await _tap(tester, find.text(AppStrings.reasonShopReason));
    expect(server.transitions.single, {
      'visit_ids': [101],
      'action': 'cancel',
      'cancel_reason': 'shop_reason',
    });
  });

  testWidgets('이후 전부면 이 방문 하나에 범위 칸을 싣고, 취소 안내 글이 오면 보낼 것 시트를 띄운다', (tester) async {
    final server = _Server(
      notice: [
        {'kind': 'series_cancel', 'text': '취소 안내 글'},
      ],
    );
    await _open(tester, server, '/visits/101');
    await _tap(tester, _button(AppStrings.actionCancelVisit));
    await _tap(tester, _button(AppStrings.seriesFollowing));
    await _tap(tester, find.text(AppStrings.reasonCustomerRequest));
    expect(server.transitions.single, {
      'visit_ids': [101],
      'action': 'cancel',
      'cancel_reason': 'customer_request',
      'scope': 'following',
      'family': true,
      'skip_visit_ids': <int>[],
    });
    expect(find.byType(SendBundleSheet), findsOneWidget);
    expect(find.text(AppStrings.bundlePartSeriesCancel), findsOneWidget);
  });

  testWidgets('같은 회차에 보리가 있으면 누구의 예약을 취소할지 묻고, 두부만은 family false 에 두부 하나', (tester) async {
    final server = _Server(withBori: true);
    await _open(tester, server, '/visits/101');
    await _tap(tester, _button(AppStrings.actionCancelVisit));
    await _tap(tester, _button(AppStrings.seriesFollowing));
    expect(find.text(AppStrings.seriesFamilyCancel), findsOneWidget);
    await _tap(tester, _button('두부만'));
    await _tap(tester, find.text(AppStrings.reasonShopReason));
    expect(server.transitions.single['visit_ids'], [101]);
    expect(server.transitions.single['family'], isFalse);
  });

  testWidgets('범위 시트를 닫으면 사유도 묻지 않고 보내지 않는다', (tester) async {
    final server = _Server();
    await _open(tester, server, '/visits/101');
    await _tap(tester, _button(AppStrings.actionCancelVisit));
    await tester.tapAt(const Offset(10, 10));
    await settle(tester);
    expect(find.text(AppStrings.cancelReasonTitle), findsNothing);
    expect(server.transitions, isEmpty);
  });

  testWidgets('묶음이 아니면 범위를 묻지 않는다', (tester) async {
    final server = _Server(series: false);
    await _open(tester, server, '/visits/101');
    await _tap(tester, _button(AppStrings.actionCancelVisit));
    expect(find.text(AppStrings.seriesCancelQuestion), findsNothing);
    expect(find.text(AppStrings.cancelReasonTitle), findsOneWidget);
  });

  testWidgets('노쇼는 묶음이어도 범위를 묻지 않는다', (tester) async {
    final server = _Server();
    await _open(tester, server, '/visits/101');
    await _tap(tester, _button(AppStrings.actionNoShow));
    expect(find.text(AppStrings.seriesCancelQuestion), findsNothing);
    expect(find.text(AppStrings.noShowConfirm), findsOneWidget);
  });

  testWidgets('하루 마무리의 취소도 반복 예약이면 범위를 묻는다', (tester) async {
    final server = _Server();
    await _open(tester, server, '/days/2026-10-02/wrap-up');
    await _tap(tester, _button(AppStrings.actionCancelVisit));
    expect(find.text(AppStrings.seriesCancelQuestion), findsOneWidget);
    await _tap(tester, _button(AppStrings.seriesFollowing));
    await _tap(tester, find.text(AppStrings.reasonShopReason));
    expect(server.transitions.single['scope'], 'following');
  });

  testWidgets('하루 마무리에서 상세를 읽지 못하면 묻지 않고 이 예약만 취소한다', (tester) async {
    final server = _Server(detailFails: true);
    await _open(tester, server, '/days/2026-10-02/wrap-up');
    await _tap(tester, _button(AppStrings.actionCancelVisit));
    expect(find.text(AppStrings.seriesCancelQuestion), findsNothing);
    await _tap(tester, find.text(AppStrings.reasonShopReason));
    expect(server.transitions.single.containsKey('scope'), isFalse);
  });
}
