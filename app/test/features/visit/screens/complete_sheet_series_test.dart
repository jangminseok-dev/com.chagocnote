// 완료 시트의 다음 예약이 이미 있을 때와 마지막 회차의 이어 잡기(⑭-2).
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/core/time/today_provider.dart';
import 'package:chagocnote/design/widgets/app_button.dart';
import 'package:chagocnote/design/widgets/app_card.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/customer_test_app.dart';
import '../../../support/fake_http_client_adapter.dart';
import '../../../support/scale_shots.dart';
import '../../../support/visit_fixtures.dart';
import '../../../support/visit_test_backend.dart';

final _today = [todayProvider.overrideWithValue(DateTime(2026, 10, 2))];

/// 미용 중인 101(두부). 완료하면 [draft] 의 초안을 준다.
class _Server {
  _Server(this.draft);

  final Map<String, dynamic> draft;
  var status = 'in_progress';
  Map<String, dynamic>? saved;

  VisitTestBackend backend() => VisitTestBackend({
    'GET /v1/shops/3/visits/101': (o, b) =>
        FakeResponse(statusCode: 200, data: visitDetailJson(visit: visitJson(status: status))),
    'POST /v1/shops/3/visits/transitions': (o, b) {
      status = 'completed';
      return FakeResponse(
        statusCode: 200,
        data: {
          'visits': [visitJson(status: status)],
        },
      );
    },
    'GET /v1/shops/3/visits/101/next-draft': (o, b) => FakeResponse(statusCode: 200, data: draft),
    'GET /v1/shops/3/visits/repeat-preview': (o, b) => FakeResponse(
      statusCode: 200,
      data: repeatPreviewJson(
        first: (o.queryParameters['starts_at'] as String).substring(0, 10),
        at: (o.queryParameters['starts_at'] as String).substring(11, 16),
        weeks: o.queryParameters['interval_weeks'] as int,
        count: o.queryParameters['count'] as int,
      ),
    ),
    'POST /v1/shops/3/visits': (o, body) {
      saved = bodyOf(body);
      return FakeResponse(statusCode: 201, data: savedJson([visitJson(visitId: 201)]));
    },
    'POST /v1/shops/3/visits/201/send-bundle': (o, b) =>
        const FakeResponse(statusCode: 200, data: {'parts': <Object>[]}),
  });
}

Map<String, dynamic> _lastOfSeries() => nextDraftJson(
  // 초안의 날짜(10월 30일 14:00)와 다르다 — 이어 잡기는 반복의 첫 날짜로 연다.
  repeat: {'interval_weeks': 4, 'count': 6, 'starts_at': '2026-11-27T15:00:00+09:00'},
);

Map<String, dynamic> _withUpcoming() => nextDraftJson(upcomingStartsAt: '2026-10-30T14:00:00+09:00');

Finder _button(String label) => find.byWidgetPredicate((w) => w is AppButton && w.label == label);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.tap(finder.first);
  await settle(tester);
}

Future<void> _completeOn(WidgetTester tester, _Server server) async {
  final setup = CustomerTestSetup(server.backend().call, overrides: _today);
  addTearDown(setup.container.dispose);
  useTallView(tester, height: 1400);
  await pushOnHome<Object?>(tester, setup, '/visits/101');
  await _tap(tester, _button(AppStrings.actionComplete));
  await _tap(tester, _button(AppStrings.completeWithoutRecord));
}

void main() {
  testWidgets('다음 예약이 이미 있으면 그 날짜를 보이고 기본 단추는 완료, 누르면 닫힌다', (tester) async {
    await _completeOn(tester, _Server(_withUpcoming()));
    expect(find.text(AppStrings.upcomingTitle), findsOneWidget);
    expect(find.text('10월 30일 금 14:00'), findsOneWidget);
    final done = tester.widget<AppButton>(_button(AppStrings.completeDone));
    expect(done.filled, isTrue);
    expect(tester.widget<AppButton>(_button(AppStrings.actionNextReservation)).filled, isFalse);
    expect(_button(AppStrings.close), findsNothing);
    // 초안의 날짜 줄은 없다 — 같은 날을 두 번 읽지 않게.
    expect(find.text(AppStrings.nextDraftCaption), findsNothing);

    await _tap(tester, _button(AppStrings.completeDone));
    expect(find.text(AppStrings.completeTitle), findsNothing);
    expect(find.byKey(ScreenKeys.registerVisit), findsNothing);
  });

  testWidgets('마지막 회차면 같은 조건으로 6번 더 잡기와 그 아래 4주마다, 첫 날짜부터', (tester) async {
    await _completeOn(tester, _Server(_lastOfSeries()));
    expect(_button('같은 조건으로 6번 더 잡기'), findsOneWidget);
    expect(find.text('4주마다, 11월 27일 금 15:00부터'), findsOneWidget);
    expect(tester.widget<AppButton>(_button(AppStrings.actionNextReservation)).filled, isFalse);
    expect(_button(AppStrings.close), findsOneWidget);
  });

  testWidgets('이어 잡기를 누르면 회차 목록이 찬 등록 화면이고, 저장하면 반복으로 등록한다', (tester) async {
    final server = _Server(_lastOfSeries());
    await _completeOn(tester, server);
    await _tap(tester, _button('같은 조건으로 6번 더 잡기'));

    expect(find.byKey(ScreenKeys.registerVisit), findsOneWidget);
    expect(find.text('4주마다, 6번'), findsOneWidget);
    expect(find.text('11월 27일 금 15:00'), findsOneWidget);
    await _tap(tester, _button('6번 예약하기'));
    expect(server.saved!['starts_at'], '2026-11-27T15:00:00+09:00');
    expect(server.saved!['repeat'], {'interval_weeks': 4, 'count': 6, 'skip': <int>[]});
  });

  testWidgets('둘 다 없으면 지금 그대로 — 다음 예약 잡기가 기본이고 닫기가 있다', (tester) async {
    await _completeOn(tester, _Server(nextDraftJson()));
    expect(find.text(AppStrings.upcomingTitle), findsNothing);
    expect(find.textContaining('더 잡기'), findsNothing);
    expect(tester.widget<AppButton>(_button(AppStrings.actionNextReservation)).filled, isTrue);
    expect(_button(AppStrings.close), findsOneWidget);
  });

  Finder sheet() => find.ancestor(of: find.text(AppStrings.completeTitle), matching: find.byType(AppCard)).first;

  layoutShots('value-complete-sheet-series', ScreenKeys.visitDetail, height: 844, target: sheet, (tester) async {
    await _completeOn(tester, _Server(_lastOfSeries()));
  });

  layoutShots('value-complete-sheet-upcoming', ScreenKeys.visitDetail, height: 844, target: sheet, (tester) async {
    await _completeOn(tester, _Server(_withUpcoming()));
  });
}
