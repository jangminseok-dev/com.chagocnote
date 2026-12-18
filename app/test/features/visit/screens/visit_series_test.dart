// 방문 상세의 반복 예약 줄과 묶음 목록(⑭-2).
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/core/time/today_provider.dart';
import 'package:chagocnote/features/visit/api/visit_models.dart';
import 'package:chagocnote/features/visit/screens/visit_series_screen.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/customer_test_app.dart';
import '../../../support/fake_http_client_adapter.dart';
import '../../../support/scale_shots.dart';
import '../../../support/visit_fixtures.dart';
import '../../../support/visit_test_backend.dart';

final _today = [todayProvider.overrideWithValue(DateTime(2026, 10, 2))];

Map<String, dynamic> _bori(int id, String date, {String status = 'reserved'}) =>
    visitJson(visitId: id, date: date, status: status, pet: visitPetJson(petId: 12, name: '보리'));

/// 4주마다 세 회차, 두부와 보리가 함께. 둘째 회차의 보리는 취소했다. 지금 방문은 101(첫 회차의 두부).
List<Map<String, dynamic>> _visits() => [
  visitJson(visitId: 101),
  _bori(102, '2026-10-02'),
  visitJson(visitId: 103, date: '2026-10-30'),
  _bori(104, '2026-10-30', status: 'canceled'),
  visitJson(visitId: 105, date: '2026-11-27'),
  _bori(106, '2026-11-27'),
];

VisitTestBackend _backend({Map<String, dynamic>? series, FakeHandler? list}) => VisitTestBackend({
  'GET /v1/shops/3/visits/101': (o, b) => FakeResponse(
    statusCode: 200,
    data: visitDetailJson(visit: visitJson(), group: [_bori(102, '2026-10-02')], series: series),
  ),
  'GET /v1/shops/3/visits/103': (o, b) => FakeResponse(
    statusCode: 200,
    data: visitDetailJson(visit: visitJson(visitId: 103, date: '2026-10-30'), series: series),
  ),
  'GET /v1/shops/3/visit-series/31':
      list ?? (o, b) => FakeResponse(statusCode: 200, data: visitSeriesJson(visits: _visits())),
});

Future<CustomerTestSetup> _openDetail(WidgetTester tester, VisitTestBackend backend) async {
  final setup = CustomerTestSetup(backend.call, overrides: _today);
  addTearDown(setup.container.dispose);
  useTallView(tester, height: 1400);
  await pushOnHome<Object?>(tester, setup, '/visits/101');
  return setup;
}

void main() {
  testWidgets('묶음이 아닌 방문에는 반복 예약 줄이 없다', (tester) async {
    await _openDetail(tester, _backend());
    expect(find.byKey(ScreenKeys.visitDetail), findsOneWidget);
    expect(find.byKey(VisitSeriesRow.rowKey), findsNothing);
  });

  testWidgets('묶음이면 반복 예약과 4주마다, 6번 중 3번째가 보이고 화면 읽기는 한 줄로 읽는다', (tester) async {
    await _openDetail(tester, _backend(series: seriesBriefJson()));
    expect(find.text(AppStrings.seriesTitle), findsOneWidget);
    expect(find.text('4주마다, 6번 중 3번째'), findsOneWidget);
    expect(find.bySemanticsLabel('반복 예약, 4주마다, 6번 중 3번째'), findsOneWidget);
  });

  testWidgets('줄을 누르면 회차마다 한 줄 — 가족은 이름을 쉼표로, 상태가 다르면 이름마다 상태', (tester) async {
    await _openDetail(tester, _backend(series: seriesBriefJson()));
    await tester.tap(find.byKey(VisitSeriesRow.rowKey));
    await settle(tester);

    expect(find.byKey(ScreenKeys.visitSeries), findsOneWidget);
    expect(find.text('4주마다, 3번'), findsOneWidget);
    expect(find.text('10월 2일 금 14:00'), findsOneWidget);
    expect(find.text('두부, 보리'), findsNWidgets(2));
    expect(find.text('두부 예약, 보리 취소'), findsOneWidget);
  });

  testWidgets('회차 줄을 누르면 그 회차의 방문 상세로 간다', (tester) async {
    final setup = await _openDetail(tester, _backend(series: seriesBriefJson()));
    await tester.tap(find.byKey(VisitSeriesRow.rowKey));
    await settle(tester);
    await tester.tap(find.text('10월 30일 금 14:00'));
    await settle(tester);
    expect(setup.calls, contains('GET /v1/shops/3/visits/103'));
    expect(find.byKey(ScreenKeys.visitDetail), findsOneWidget);
  });

  testWidgets('묶음을 읽지 못하면(404) 돌아가기가 있다', (tester) async {
    await _openDetail(
      tester,
      _backend(
        series: seriesBriefJson(),
        list: (o, b) => const FakeResponse(
          statusCode: 404,
          data: {'code': 'VISIT_SERIES_NOT_FOUND', 'message': 'x'},
        ),
      ),
    );
    await tester.tap(find.byKey(VisitSeriesRow.rowKey));
    await settle(tester);
    expect(find.text(AppStrings.goBack), findsOneWidget);
  });

  test('같은 시각의 방문을 한 회차로 묶고 차례는 서버 그대로다', () {
    final series = VisitSeries.fromJson(visitSeriesJson(visits: _visits()));
    final slots = seriesSlots(series.visits);
    expect([for (final s in slots) s.visits.map((v) => v.visitId).toList()], [
      [101, 102],
      [103, 104],
      [105, 106],
    ]);
    expect(slotStatus(slots[0]), '예약');
  });

  layoutShots('value-visit-series', ScreenKeys.visitSeries, height: 844, (tester) async {
    final setup = CustomerTestSetup(_backend(series: seriesBriefJson()).call, overrides: _today);
    addTearDown(setup.container.dispose);
    await pushOnHome<Object?>(tester, setup, '/visit-series/31?visit=101');
  });

  layoutShots('value-visit-series-row', ScreenKeys.visitDetail, height: 1400, (tester) async {
    final setup = CustomerTestSetup(_backend(series: seriesBriefJson(position: 12, total: 12)).call, overrides: _today);
    addTearDown(setup.container.dispose);
    await pushOnHome<Object?>(tester, setup, '/visits/101');
  });
}
