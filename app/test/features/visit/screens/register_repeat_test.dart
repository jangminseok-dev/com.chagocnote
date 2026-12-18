// 예약 등록의 반복(⑭-2) — 반복 줄, 반복 시트, 회차 목록, [N번 예약하기].
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/core/time/today_provider.dart';
import 'package:chagocnote/design/widgets/app_button.dart';
import 'package:chagocnote/features/visit/screens/repeat_section.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/customer_test_app.dart';
import '../../../support/fake_http_client_adapter.dart';
import '../../../support/scale_shots.dart';
import '../../../support/visit_fixtures.dart';
import '../../../support/visit_test_backend.dart';

final _today = [todayProvider.overrideWithValue(DateTime(2026, 9, 23))];

/// 반복 기본값·미리 보기·등록·보낼 것을 정해 둔 가짜 서버. [preview] 는 질의를 받아 응답 바디를 만든다.
class _Server {
  _Server({
    Map<String, dynamic>? defaults,
    this.defaultsFail = false,
    this.previewFail = false,
    Map<String, dynamic> Function(Map<String, dynamic> query)? preview,
  }) : _defaults = defaults ?? repeatDefaultsJson(intervalWeeks: 5, source: 'cycle', petId: 11, cycleWeeks: 5),
       _preview = preview ??
           ((q) => repeatPreviewJson(
             first: (q['starts_at'] as String).substring(0, 10),
             weeks: q['interval_weeks'] as int,
             count: q['count'] as int,
           ));

  final Map<String, dynamic> _defaults;
  final Map<String, dynamic> Function(Map<String, dynamic> query) _preview;
  bool defaultsFail;
  bool previewFail;
  final previews = <Map<String, dynamic>>[];
  Map<String, dynamic>? sent;

  VisitTestBackend backend() => VisitTestBackend({
    'GET /v1/shops/3/visits/repeat-defaults': (o, b) => defaultsFail
        ? const FakeResponse(statusCode: 500, data: {'code': 'INTERNAL', 'message': 'x'})
        : FakeResponse(statusCode: 200, data: _defaults),
    'GET /v1/shops/3/visits/repeat-preview': (o, b) {
      previews.add(o.queryParameters);
      return previewFail
          ? const FakeResponse(statusCode: 500, data: {'code': 'INTERNAL', 'message': 'x'})
          : FakeResponse(statusCode: 200, data: _preview(o.queryParameters));
    },
    'POST /v1/shops/3/visits': (o, body) {
      sent = bodyOf(body);
      return FakeResponse(statusCode: 201, data: savedJson([visitJson()]));
    },
    'POST /v1/shops/3/visits/101/send-bundle': (o, b) =>
        const FakeResponse(statusCode: 200, data: {'parts': <Object>[]}),
  });
}

Future<CustomerTestSetup> _openForm(WidgetTester tester, _Server server) async {
  final setup = CustomerTestSetup(server.backend().call, overrides: _today);
  addTearDown(setup.container.dispose);
  useTallView(tester, height: 2600);
  await pushOnHome<DateTime>(tester, setup, '/visits/new?date=2026-10-02');
  await tester.tap(find.text('두부').first);
  await settle(tester);
  await tester.tap(find.bySemanticsLabel('14:00').first);
  await settle(tester);
  return setup;
}

Future<void> _turnOnRepeat(WidgetTester tester) async {
  await tester.tap(find.byKey(RepeatLine.lineKey));
  await settle(tester);
  await tester.tap(find.text(AppStrings.repeatApply));
  await settle(tester);
}

Finder _button(String label) => find.byWidgetPredicate((w) => w is AppButton && w.label == label);

Finder _skipOf(String when) => find.descendant(
  of: find.ancestor(of: find.text(when), matching: find.byType(Row)).first,
  matching: find.text(AppStrings.repeatSkip),
);

void main() {
  testWidgets('반복 줄은 처음에 안 함이고, 누르면 기본값(5주, 6번)과 근거 줄이 보인다', (tester) async {
    await _openForm(tester, _Server());
    expect(find.text(AppStrings.repeatOff), findsOneWidget);

    await tester.tap(find.byKey(RepeatLine.lineKey));
    await settle(tester);
    expect(find.text('5주마다'), findsOneWidget);
    expect(find.text('6번'), findsOneWidget);
    expect(find.text('두부는 보통 5주마다 와요'), findsOneWidget);
    expect(find.text(AppStrings.repeatCountNote), findsOneWidget);
    // 처음 켤 때는 끌 것이 없다.
    expect(find.text(AppStrings.repeatTurnOff), findsNothing);

    // 간격을 바꾸면 근거 줄이 사라진다 — 바꾼 값은 주기에서 온 것이 아니다.
    await tester.tap(find.bySemanticsLabel(AppStrings.repeatLonger));
    await settle(tester);
    expect(find.text('6주마다'), findsOneWidget);
    expect(find.text('두부는 보통 5주마다 와요'), findsNothing);
  });

  testWidgets('기본값을 읽지 못하면 4주, 6번이고 근거 줄이 없다', (tester) async {
    await _openForm(tester, _Server(defaultsFail: true));
    await tester.tap(find.byKey(RepeatLine.lineKey));
    await settle(tester);
    expect(find.text('4주마다'), findsOneWidget);
    expect(find.text('6번'), findsOneWidget);
    expect(find.text(AppStrings.repeatBasisShop), findsNothing);
  });

  testWidgets('이대로 하기 뒤 회차 여섯이 보이고, 한 줄을 빼면 5번 예약하기이고 바디의 skip 에 그 번호', (tester) async {
    final server = _Server();
    await _openForm(tester, server);
    await _turnOnRepeat(tester);

    expect(find.text('5주마다, 6번'), findsOneWidget);
    expect(server.previews.last, {
      'customer_id': 7,
      'pet_ids': [11],
      'starts_at': '2026-10-02T14:00:00+09:00',
      'duration_minutes': 90,
      'menu_ids': [1],
      'interval_weeks': 5,
      'count': 6,
    });
    expect(find.text('10월 2일 금 14:00'), findsOneWidget);
    expect(find.text('11월 6일 금 14:00'), findsOneWidget);
    expect(_button('6번 예약하기'), findsOneWidget);
    // 반복을 켜면 [지금 시작]이 없다.
    expect(find.text(AppStrings.startNow), findsNothing);

    await tester.tap(_skipOf('11월 6일 금 14:00'));
    await settle(tester);
    expect(_button('5번 예약하기'), findsOneWidget);
    expect(find.text(AppStrings.repeatRestore), findsOneWidget);

    await tester.tap(_button('5번 예약하기'));
    await settle(tester);
    expect(server.sent!['repeat'], {'interval_weeks': 5, 'count': 6, 'skip': [2]});
    expect(server.sent!['walk_in'], isFalse);
  });

  testWidgets('이미 예약이 있는 회차는 빠진 채로 보이고 되돌릴 수 없으며 등록에 실린다', (tester) async {
    final server = _Server(
      preview: (q) => repeatPreviewJson(weeks: q['interval_weeks'] as int, count: q['count'] as int, taken: {3}),
    );
    await _openForm(tester, server);
    await _turnOnRepeat(tester);

    expect(find.text(AppStrings.repeatTaken), findsOneWidget);
    expect(_button('5번 예약하기'), findsOneWidget);
    expect(find.text(AppStrings.repeatRestore), findsNothing);

    await tester.tap(_button('5번 예약하기'));
    await settle(tester);
    expect(server.sent!['repeat']['skip'], [3]);
  });

  testWidgets('둘만 남으면 남은 줄에 빼기가 없다', (tester) async {
    await _openForm(tester, _Server(preview: (q) => repeatPreviewJson(weeks: 5, count: 3)));
    await _turnOnRepeat(tester);
    expect(find.text(AppStrings.repeatSkip), findsNWidgets(3));
    await tester.tap(find.text(AppStrings.repeatSkip).first);
    await settle(tester);
    expect(find.text(AppStrings.repeatSkip), findsNothing);
    expect(find.text(AppStrings.repeatRestore), findsOneWidget);
  });

  testWidgets('1년 밖 회차가 있으면 1년 안의 N번만 잡을 수 있다고 알린다', (tester) async {
    await _openForm(tester, _Server(preview: (q) => repeatPreviewJson(weeks: 12, count: 6, beyondHorizon: 2)));
    await _turnOnRepeat(tester);
    expect(find.text('1년 안의 4번만 잡을 수 있어요'), findsOneWidget);
    expect(_button('4번 예약하기'), findsOneWidget);
  });

  testWidgets('회차의 경고는 지금 경고와 같은 글로 날짜 아래에 보인다', (tester) async {
    await _openForm(
      tester,
      _Server(preview: (q) => repeatPreviewJson(weeks: 5, count: 3, warnings: {2: ['closed_day']})),
    );
    await _turnOnRepeat(tester);
    expect(find.text(AppStrings.warningClosedDay), findsOneWidget);
    // 화면 읽기는 날짜와 경고를 한 줄로 읽는다.
    expect(find.bySemanticsLabel('11월 6일 금 14:00, ${AppStrings.warningClosedDay}'), findsOneWidget);
  });

  testWidgets('날짜를 바꾸면 뺀 회차가 지워지고, 시각을 바꾸면 남는다', (tester) async {
    final server = _Server();
    await _openForm(tester, server);
    await _turnOnRepeat(tester);
    await tester.tap(find.text(AppStrings.repeatSkip).at(1));
    await settle(tester);
    expect(_button('5번 예약하기'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('15:00').first);
    await settle(tester);
    expect(_button('5번 예약하기'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel(RegExp(r'^10월 3일')).first);
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('14:00').first);
    await settle(tester);
    expect(_button('6번 예약하기'), findsOneWidget);
  });

  testWidgets('미리 보기를 읽지 못하면 다시 시도 줄이고 저장 단추가 눌리지 않는다', (tester) async {
    final server = _Server(previewFail: true);
    await _openForm(tester, server);
    await _turnOnRepeat(tester);
    expect(find.text(AppStrings.retry), findsOneWidget);
    final save = tester.widget<AppButton>(find.byWidgetPredicate((w) => w is AppButton && w.label.endsWith('예약하기')));
    expect(save.onPressed, isNull);

    server.previewFail = false;
    await tester.tap(find.text(AppStrings.retry));
    await settle(tester);
    expect(_button('6번 예약하기'), findsOneWidget);
  });

  testWidgets('반복을 끄면 줄이 안 함이고 바디에 repeat 키가 없다', (tester) async {
    final server = _Server();
    await _openForm(tester, server);
    await _turnOnRepeat(tester);
    await tester.tap(find.byKey(RepeatLine.lineKey));
    await settle(tester);
    await tester.tap(find.text(AppStrings.repeatTurnOff));
    await settle(tester);
    expect(find.text(AppStrings.repeatOff), findsOneWidget);
    await tester.tap(find.byWidgetPredicate((w) => w is AppButton && w.label.endsWith('14:00 예약하기')));
    await settle(tester);
    expect(server.sent!.containsKey('repeat'), isFalse);
  });

  layoutShots('value-register-repeat', ScreenKeys.registerVisit, height: 1900, (tester) async {
    final server = _Server(
      preview: (q) => repeatPreviewJson(
        weeks: q['interval_weeks'] as int,
        count: q['count'] as int,
        warnings: {
          2: ['closed_day'],
          4: ['overlap', 'outside_hours'],
        },
        taken: {5},
      ),
    );
    final setup = CustomerTestSetup(server.backend().call, overrides: _today);
    addTearDown(setup.container.dispose);
    useTallView(tester, height: 2600);
    await pushOnHome<DateTime>(tester, setup, '/visits/new?date=2026-10-02');
    await tester.tap(find.text('두부').first);
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('14:00').first);
    await settle(tester);
    await _turnOnRepeat(tester);
    await tester.tap(find.text(AppStrings.repeatSkip).at(2));
    await settle(tester);
    // 목록이 보이게 굴린다.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await settle(tester);
  });

  // 간격의 근거 셋 — 주기가 길어 자른 것, 주기, 매장 기본 간격.
  for (final (name, defaults) in [
    ('value-repeat-sheet', repeatDefaultsJson(intervalWeeks: 12, source: 'cycle', petId: 11, cycleWeeks: 14)),
    ('value-repeat-sheet-cycle', repeatDefaultsJson(intervalWeeks: 5, source: 'cycle', petId: 11, cycleWeeks: 5)),
    ('value-repeat-sheet-shop', repeatDefaultsJson(intervalWeeks: 4, source: 'shop')),
  ]) {
    layoutShots(
      name,
      ScreenKeys.registerVisit,
      height: 844,
      target: () => find.byType(BottomSheet),
      (tester) async {
        final server = _Server(defaults: defaults);
        final setup = CustomerTestSetup(server.backend().call, overrides: _today);
        addTearDown(setup.container.dispose);
        useTallView(tester, height: 2600);
        await pushOnHome<DateTime>(tester, setup, '/visits/new?date=2026-10-02');
        await tester.tap(find.text('두부').first);
        await settle(tester);
        await tester.tap(find.byKey(RepeatLine.lineKey));
        await settle(tester);
      },
    );
  }
}
