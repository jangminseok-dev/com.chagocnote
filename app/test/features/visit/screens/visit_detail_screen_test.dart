import 'dart:async';

import 'package:chagocnote/core/proxy/media_images.dart';
import 'package:chagocnote/core/proxy/media_picker.dart';
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/core/time/grooming_cycle.dart';
import 'package:chagocnote/features/visit/api/record_models.dart';
import 'package:chagocnote/features/visit/screens/visit_detail_who_card.dart';
import 'package:chagocnote/features/visit/screens/visit_training_card.dart';
import 'package:chagocnote/features/visit/state/upload_job.dart';
import 'package:chagocnote/features/visit/state/upload_queue.dart';
import 'package:chagocnote/design/widgets/app_button.dart';
import 'package:chagocnote/design/widgets/app_card.dart';
import 'package:chagocnote/design/widgets/app_end_line.dart';
import 'package:chagocnote/design/widgets/app_name_note.dart';
import 'package:chagocnote/core/time/today_provider.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chagocnote/features/visit/screens/send_bundle_sheet.dart';

import '../../../support/customer_fixtures.dart';
import '../../../support/customer_test_app.dart';
import '../../../support/form_settings_fixtures.dart';
import '../../../support/upload_fakes.dart';
import '../../../support/fake_http_client_adapter.dart';
import '../../../support/visit_fixtures.dart';
import '../../../support/visit_test_backend.dart';
import '../../../support/scale_shots.dart';

final _today = [todayProvider.overrideWithValue(DateTime(2026, 10, 2))];

const _reportPath = '/v1/shops/3/visits/101/report';

/// 방문 101(두부)을 [status]로 보이는 서버. 전이를 받으면 상태를 바꿔 다음
/// 조회에 반영한다. [withBori]면 102(보리)가 같은 묶음·같은 상태다.
/// 서버 계약대로 `group`은 자기를 뺀 형제만 준다. [report]는 알림장 링크의 상태다 — 끊으면 '안 보냄'이 된다.
class _Server {
  _Server({this.status = 'reserved', this.withBori = false}) {
    backend = VisitTestBackend({
      'GET /v1/shops/3/visits/101': (o, b) => FakeResponse(
        statusCode: 200,
        data: visitDetailJson(
          visit: _dubu(),
          group: [if (withBori) _bori()],
          record: record,
          report: report,
          // 서버 계약 — 살아 있는 링크면 report_sent, 결제를 적었으면 paid(⑬).
          marks: [if (paid) 'paid', if (report['status'] == 'live') 'report_sent'],
          reportSkipped: reportSkipped,
        ),
      ),
      'GET /v1/shops/3/training-form': (o, b) =>
          formResponse ??
          FakeResponse(statusCode: 200, data: trainingFormJson()),
      'GET /v1/shops/3/visits/102': (o, b) => FakeResponse(
        statusCode: 200,
        data: visitDetailJson(visit: _bori(), group: [_dubu()]),
      ),
      'POST /v1/shops/3/visits/transitions': (o, body) {
        final sent = bodyOf(body);
        transitions.add(sent);
        cancelReason = sent['cancel_reason'] as String?;
        status = switch (sent['action']) {
          'start' => 'in_progress',
          'complete' => 'completed',
          'cancel' => 'canceled',
          'no_show' => 'no_show',
          _ => 'reserved',
        };
        return FakeResponse(
          statusCode: 200,
          data: {
            'visits': [_dubu()],
          },
        );
      },
      'GET /v1/shops/3/visits/101/next-draft': (o, b) =>
          FakeResponse(statusCode: 200, data: nextDraftJson()),
      'DELETE /v1/shops/3/visits/101/record': (o, b) {
        record = null;
        return const FakeResponse(statusCode: 204);
      },
      'PUT /v1/shops/3/visits/101/record': (o, body) {
        recordPuts.add(bodyOf(body));
        return FakeResponse(statusCode: 200, data: recordJson());
      },
      // 알림장(⑤) — 미리보기 화면이 읽는 것과 링크 끊기.
      'GET $_reportPath': (o, b) =>
          FakeResponse(statusCode: 200, data: visitReportJson(link: report)),
      'DELETE $_reportPath': (o, b) {
        report = reportLinkJson();
        return const FakeResponse(statusCode: 204);
      },
      'DELETE /v1/shops/3/visits/101/report-skip': (o, b) {
        reportSkipped = false;
        return const FakeResponse(statusCode: 204);
      },
    });
  }

  String status;
  String? cancelReason;
  Map<String, dynamic>? record;

  /// 교육 양식 읽기의 응답. null 이면 기본 양식.
  FakeResponse? formResponse;
  Map<String, dynamic> report = reportLinkJson();
  bool paid = false;
  bool reportSkipped = false;
  final bool withBori;
  final transitions = <Map<String, dynamic>>[];
  final settingsPuts = <Map<String, dynamic>>[];
  final recordPuts = <Map<String, dynamic>>[];
  late final VisitTestBackend backend;

  Map<String, dynamic> _dubu() =>
      visitJson(status: status, cancelReason: cancelReason);
  Map<String, dynamic> _bori() => visitJson(
    visitId: 102,
    status: status,
    pet: visitPetJson(petId: 12, name: '보리'),
  );
}

Future<void> _open(WidgetTester tester, CustomerTestSetup setup) async {
  useTallView(tester, height: 1200);
  await pushOnHome<Object?>(tester, setup, '/visits/101');
}

/// 두 값이 양 끝에 놓인 줄 하나.
Finder _line(String start, String end) => find.ancestor(
  of: find.text(end),
  matching: find.ancestor(of: find.text(start), matching: find.byType(AppEndLine)),
);

/// 이름 카드의 글을 차례대로 — 이름, 품종과 몸무게, 상태, 끝낸 일.
List<String> _whoCard(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: find.byType(VisitWhoCard), matching: find.byType(Text)),
  ))
    text.data!,
];

Finder _button(String label) =>
    find.byWidgetPredicate((w) => w is AppButton && w.label == label);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settle(tester);
}

Future<void> _more(WidgetTester tester, String label) async {
  await _tap(tester, find.bySemanticsLabel(AppStrings.more));
  await _tap(tester, find.text(label));
}

void main() {
  testWidgets('예약됨이면 날짜·메뉴·메모·지난 방문·노쇼 횟수와 [노쇼 · 취소 · 시작]을 보인다', (
    tester,
  ) async {
    final server = _Server();
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    expect(find.byKey(ScreenKeys.visitDetail), findsOneWidget);
    expect(find.text('두부'), findsOneWidget);
    expect(find.text(AppStrings.statusReserved), findsOneWidget);
    // 이름 카드에 품종·몸무게, 넘기기 아래에 보호자.
    expect(find.text('말티푸, 4.2kg'), findsOneWidget);
    expect(find.text(AppStrings.ownerLine('이수진')), findsOneWidget);
    expect(find.text('10월 2일 금 14:00 – 15:30'), findsOneWidget);
    expect(find.text('목욕'), findsOneWidget);
    expect(find.text('발톱 짧게'), findsOneWidget);
    expect(_line('9월 2일 수', AppStrings.noShowCount(0)), findsOneWidget);
    expect(_button(AppStrings.actionNoShow), findsOneWidget);
    expect(_button(AppStrings.actionCancelVisit), findsOneWidget);
    expect(_button(AppStrings.actionStart), findsOneWidget);
    expect(_button(AppStrings.actionComplete), findsNothing);
  });

  testWidgets('시작은 같은 묶음·같은 상태의 방문을 한 번에 보내고, 다시 불러와 미용 중으로 보인다', (
    tester,
  ) async {
    final server = _Server(withBori: true);
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);
    expect(find.text(AppStrings.groupLabel), findsOneWidget);

    await _tap(tester, _button(AppStrings.actionStart));

    expect(server.transitions.single, {
      'visit_ids': [101, 102],
      'action': 'start',
    });
    expect(find.text(AppStrings.statusInProgress), findsWidgets);
    expect(_button(AppStrings.actionComplete), findsOneWidget);
  });

  testWidgets('묶음이라도 상태가 다른 방문은 함께 보내지 않는다', (tester) async {
    final server = _Server();
    server.backend.routes['GET /v1/shops/3/visits/101'] = (o, b) {
      final dubu = visitJson();
      final bori = visitJson(
        visitId: 102,
        status: 'canceled',
        pet: visitPetJson(petId: 12, name: '보리'),
      );
      return FakeResponse(
        statusCode: 200,
        data: visitDetailJson(visit: dubu, group: [bori]),
      );
    };
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await _tap(tester, _button(AppStrings.actionStart));

    expect(server.transitions.single['visit_ids'], [101]);
  });

  testWidgets('취소는 사유를 고른 뒤 보내고, 시트를 닫으면 보내지 않는다', (tester) async {
    final server = _Server();
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await _tap(tester, _button(AppStrings.actionCancelVisit));
    expect(find.text(AppStrings.cancelReasonTitle), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await settle(tester);
    expect(server.transitions, isEmpty);

    await _tap(tester, _button(AppStrings.actionCancelVisit));
    await _tap(tester, find.text(AppStrings.reasonShopReason));

    expect(server.transitions.single, {
      'visit_ids': [101],
      'action': 'cancel',
      'cancel_reason': 'shop_reason',
    });
    expect(find.text(AppStrings.reasonShopReason), findsOneWidget);
  });

  testWidgets('노쇼는 한 번 묻고 보낸다', (tester) async {
    final server = _Server();
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await _tap(tester, _button(AppStrings.actionNoShow));
    expect(find.text(AppStrings.noShowConfirm), findsOneWidget);
    await _tap(tester, _button(AppStrings.actionNoShow).last);

    expect(server.transitions.single['action'], 'no_show');
    expect(find.text(AppStrings.statusNoShow), findsOneWidget);
  });

  testWidgets('미용 중이면 [완료]만 있고, 완료는 기록 화면(완료 모드)을 열어 완료한 뒤 다음 예약 시트를 띄운다', (
    tester,
  ) async {
    final server = _Server(status: 'in_progress', withBori: true);
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);
    expect(_button(AppStrings.actionStart), findsNothing);

    await _tap(tester, _button(AppStrings.actionComplete));
    expect(find.byKey(ScreenKeys.visitRecord), findsOneWidget);
    expect(setup.calls.where((c) => c.endsWith('/next-draft')), isEmpty);
    await _tap(tester, _button(AppStrings.completeWithRecord));

    expect(server.recordPuts, hasLength(1));
    expect(server.transitions.single, {
      'visit_ids': [101, 102],
      'action': 'complete',
    });
    // 시트는 다음 예약이 언제로 잡히는지 미리 보인다(완료한 뒤 초안을 읽는다).
    expect(find.text(AppStrings.completeTitle), findsOneWidget);
    // 줄은 간격의 출처를 말한다(⑬) — 이 초안은 매장 기본 간격으로 어림했다.
    expect(
      find.text(AppStrings.nextDraftLine(4, '10월 30일 금 14:00')),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(find.text(draftSourceLabel(CycleSource.none))).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(find.text(AppStrings.nextDraftLine(4, '10월 30일 금 14:00'))).dy),
    );
    expect(find.text(AppStrings.nextDraftCaption), findsOneWidget);
    await _tap(tester, _button(AppStrings.close));

    expect(find.byKey(ScreenKeys.registerVisit), findsNothing);
    expect(find.byKey(ScreenKeys.visitDetail), findsOneWidget);
    // 두부와 함께 온 보리 둘 다 완료다.
    expect(find.text(AppStrings.statusCompleted), findsNWidgets(2));
  });

  testWidgets('다음 예약 잡기를 고르면 완료 뒤 한 번 읽은 초안으로 예약 ②를 채워 연다', (tester) async {
    final server = _Server(status: 'in_progress');
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await _tap(tester, _button(AppStrings.actionComplete));
    await _tap(tester, _button(AppStrings.completeWithoutRecord));
    await _tap(tester, _button(AppStrings.actionNextReservation));

    final writes = [
      for (final c in setup.calls)
        if (c.contains('transitions') ||
            c.contains('next-draft') ||
            c.contains('/record'))
          c,
    ];
    expect(writes, [
      'POST /v1/shops/3/visits/transitions',
      'GET /v1/shops/3/visits/101/next-draft',
    ]);
    expect(find.byKey(ScreenKeys.registerVisit), findsOneWidget);
    expect(
      find.text(AppStrings.saveReservation('10월 30일 금 14:00')),
      findsOneWidget,
    );
  });

  testWidgets('다음 예약 잡기를 골랐는데 초안을 다시 못 읽으면 문구를 보이고 예약 화면을 열지 않는다', (
    tester,
  ) async {
    final server = _Server(status: 'in_progress');
    server.backend.routes['GET /v1/shops/3/visits/101/next-draft'] = (o, b) =>
        const FakeResponse(statusCode: 503, data: 'x');
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await _tap(tester, _button(AppStrings.actionComplete));
    await _tap(tester, _button(AppStrings.completeWithoutRecord));
    await _tap(tester, _button(AppStrings.actionNextReservation));

    expect(find.byKey(ScreenKeys.registerVisit), findsNothing);
    expect(find.textContaining('잠시 문제가 생겼어요'), findsOneWidget);
  });

  testWidgets('초안을 못 읽어도 다음 예약 시트는 미리보기 없이 뜬다', (tester) async {
    final server = _Server(status: 'in_progress');
    server.backend.routes['GET /v1/shops/3/visits/101/next-draft'] = (o, b) =>
        const FakeResponse(statusCode: 503, data: 'x');
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await _tap(tester, _button(AppStrings.actionComplete));
    await _tap(tester, _button(AppStrings.completeWithoutRecord));

    expect(server.transitions.single['action'], 'complete');
    expect(find.text(AppStrings.completeTitle), findsOneWidget);
    expect(find.textContaining('주 뒤'), findsNothing);
    expect(find.text(AppStrings.changeInterval), findsNothing);
  });

  group('완료 시트의 다음 예약 줄(⑬)', () {
    /// 미용 중인 두부(101, 아이 11) — 초안을 읽을 때마다 [drafts] 의 다음 것을 준다(마지막 것은 계속).
    _Server server(List<Map<String, dynamic>> drafts, {Map<String, dynamic>? revisit}) {
      final s = _Server(status: 'in_progress');
      var read = 0;
      s.backend.routes['GET /v1/shops/3/visits/101/next-draft'] = (o, b) =>
          FakeResponse(statusCode: 200, data: drafts[(read++).clamp(0, drafts.length - 1)]);
      s.backend.routes['GET /v1/shops/3/pets/11'] = (o, b) => FakeResponse(
        statusCode: 200,
        data: petDetailJson(pet: petJson(), revisit: revisit ?? petRevisitJson()),
      );
      s.backend.routes['PUT /v1/shops/3/pets/11/grooming-cycle'] = (o, b) =>
          const FakeResponse(statusCode: 204);
      s.backend.routes['GET /v1/shops/3/revisit-settings'] = (o, b) =>
          FakeResponse(statusCode: 200, data: revisitSettingsJson());
      s.backend.routes['PUT /v1/shops/3/revisit-settings'] = (o, body) {
        s.settingsPuts.add(bodyOf(body));
        return FakeResponse(statusCode: 200, data: revisitSettingsJson(defaultWeeks: 6));
      };
      return s;
    }

    Future<CustomerTestSetup> complete(WidgetTester tester, _Server s, {String role = 'owner'}) async {
      final setup = CustomerTestSetup(s.backend.call, role: role, overrides: _today);
      addTearDown(setup.container.dispose);
      await _open(tester, setup);
      await _tap(tester, _button(AppStrings.actionComplete));
      await _tap(tester, _button(AppStrings.completeWithoutRecord));
      return setup;
    }

    testWidgets('계산한 간격·직접 정한 간격의 줄', (tester) async {
      await complete(
        tester,
        server([nextDraftJson(startsAt: '2026-11-13T14:00:00+09:00', cycleWeeks: 6, cycleSource: 'computed')]),
      );
      expect(
        find.text(AppStrings.nextDraftLine(6, '11월 13일 금 14:00')),
        findsOneWidget,
      );
      expect(find.text('6주 뒤 11월 13일 금 14:00'), findsOneWidget);
      expect(find.text(draftSourceLabel(CycleSource.computed)), findsOneWidget);
      // 어림이 아니면 매장의 기본 간격을 바꾸는 줄이 없다.
      expect(find.text(AppStrings.changeDefaultInterval), findsNothing);
    });

    testWidgets('[간격 바꾸기]는 그 아이의 주기 시트 — 저장하면 초안을 다시 읽어 줄과 [다음 예약 잡기]가 따라간다', (tester) async {
      final s = server([
        nextDraftJson(startsAt: '2026-11-13T14:00:00+09:00', cycleWeeks: 6, cycleSource: 'computed'),
        nextDraftJson(startsAt: '2026-11-20T14:00:00+09:00', cycleWeeks: 7, cycleSource: 'manual'),
      ]);
      final setup = await complete(tester, s);

      await _tap(tester, find.text(AppStrings.changeInterval));
      await _tap(tester, find.bySemanticsLabel(AppStrings.stepUp));
      await _tap(tester, _button(AppStrings.save).last);

      expect(setup.calls, contains('PUT /v1/shops/3/pets/11/grooming-cycle'));
      expect(setup.calls.where((c) => c.endsWith('/next-draft')), hasLength(2));
      expect(find.text('7주 뒤 11월 20일 금 14:00'), findsOneWidget);
      expect(find.text('직접 정한 간격'), findsOneWidget);

      await _tap(tester, _button(AppStrings.actionNextReservation));
      expect(find.byKey(ScreenKeys.registerVisit), findsOneWidget);
      expect(find.text(AppStrings.saveReservation('11월 20일 금 14:00')), findsOneWidget);
      // 바뀐 초안을 이미 읽었다 — 다시 읽지 않는다.
      expect(setup.calls.where((c) => c.endsWith('/next-draft')), hasLength(2));
    });

    testWidgets('어림이면 사장에게 [기본 간격 바꾸기]가 있고, 고른 값만 보내고 초안을 다시 읽는다', (tester) async {
      final s = server([
        nextDraftJson(cycleWeeks: 4, cycleSource: 'none'),
        nextDraftJson(startsAt: '2026-11-13T14:00:00+09:00', cycleWeeks: 6, cycleSource: 'none'),
      ]);
      await complete(tester, s);

      await _tap(tester, find.text(AppStrings.changeDefaultInterval));
      await _tap(tester, find.bySemanticsLabel(AppStrings.stepUp));
      await _tap(tester, find.bySemanticsLabel(AppStrings.stepUp));
      await _tap(tester, _button(AppStrings.save).last);

      expect(s.settingsPuts, [
        {'default_cycle_weeks': 6},
      ]);
      expect(find.text('6주 뒤 11월 13일 금 14:00'), findsOneWidget);
      expect(find.text('매장 기본 간격(예상)'), findsOneWidget);
    });

    testWidgets('직원에게는 [기본 간격 바꾸기]가 없고 [간격 바꾸기]는 있다', (tester) async {
      await complete(tester, server([nextDraftJson(cycleWeeks: 4, cycleSource: 'none')]), role: 'staff');

      expect(find.text(AppStrings.changeDefaultInterval), findsNothing);
      expect(find.text(AppStrings.changeInterval), findsOneWidget);
    });
  });

  testWidgets('기록 화면에서 뒤로 가면 완료하지 않고 시트도 없다', (tester) async {
    final server = _Server(status: 'in_progress');
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await _tap(tester, _button(AppStrings.actionComplete));
    await _tap(tester, find.bySemanticsLabel(AppStrings.back));

    expect(server.transitions, isEmpty);
    expect(find.text(AppStrings.completeTitle), findsNothing);
    expect(find.byKey(ScreenKeys.visitDetail), findsOneWidget);
  });

  testWidgets('예약됨이면 ··· 에 [보호자에게 보내기]가 있고 누르면 보낼 것 시트가 뜬다', (tester) async {
    final server = _Server();
    server.backend.routes['POST /v1/shops/3/visits/101/send-bundle'] = (o, b) =>
        FakeResponse(statusCode: 200, data: sendBundleJson());
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await _more(tester, AppStrings.actionSendToGuardian);

    expect(find.text(AppStrings.bundleSheetTitle), findsOneWidget);
    await _tap(tester, find.byKey(SendBundleSheet.sendKey));
    expect(setup.shareSheet.shared.single, contains(fakeBundleUrl));
    await _tap(tester, find.text(AppStrings.close));
    expect(find.text(AppStrings.bundleSheetTitle), findsNothing);
    expect(find.byKey(ScreenKeys.visitDetail), findsOneWidget);
  });

  testWidgets('보낼 글을 읽지 못하거나 없으면 [보호자에게 보내기]가 그 까닭을 말한다', (tester) async {
    for (final (response, notice) in [
      (const FakeResponse(statusCode: 500, data: {'code': 'INTERNAL_ERROR', 'message': 'x'}), AppStrings.bundleLoadFailed),
      (const FakeResponse(statusCode: 200, data: {'parts': []}), AppStrings.bundleNothing),
    ]) {
      final server = _Server();
      server.backend.routes['POST /v1/shops/3/visits/101/send-bundle'] = (o, b) => response;
      final setup = CustomerTestSetup(server.backend.call, overrides: _today);
      await _open(tester, setup);

      await _more(tester, AppStrings.actionSendToGuardian);

      expect(find.text(notice), findsOneWidget);
      expect(find.text(AppStrings.bundleSheetTitle), findsNothing);
      setup.container.dispose();
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('··· 에서 바로 완료는 예약됨이라 먼저 완료한 뒤 기록을 저장한다', (tester) async {
    final server = _Server();
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await _more(tester, AppStrings.actionCompleteNow);
    await _tap(tester, _button(AppStrings.completeWithRecord));

    expect(
      [
        for (final c in setup.calls)
          if (c.contains('transitions') || c.contains('/record')) c,
      ],
      [
        'POST /v1/shops/3/visits/transitions',
        'PUT /v1/shops/3/visits/101/record',
      ],
    );
    expect(find.text(AppStrings.completeTitle), findsOneWidget);
  });

  testWidgets('완료한 방문은 버튼이 없고 ··· 에 되돌리기·다음 예약 잡기가 있다', (tester) async {
    final server = _Server(status: 'completed');
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);
    expect(_button(AppStrings.actionComplete), findsNothing);
    expect(_button(AppStrings.actionStart), findsNothing);

    await _tap(tester, find.bySemanticsLabel(AppStrings.more));
    expect(find.text(AppStrings.actionCompleteNow), findsNothing);
    expect(find.text(AppStrings.actionNextReservation), findsOneWidget);
    await _tap(tester, find.text(AppStrings.actionRevert));

    expect(server.transitions.single['action'], 'revert');
    expect(_button(AppStrings.actionStart), findsOneWidget);
  });

  testWidgets('취소한 방문의 ··· 에는 수정이 없고 되돌리기만 있다', (tester) async {
    final server = _Server(status: 'canceled');
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await _tap(tester, find.bySemanticsLabel(AppStrings.more));

    expect(find.text(AppStrings.edit), findsNothing);
    expect(find.text(AppStrings.actionRevert), findsOneWidget);
  });

  testWidgets('··· 의 수정은 수정 화면을 연다', (tester) async {
    final server = _Server();
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await _more(tester, AppStrings.edit);

    expect(find.byKey(ScreenKeys.visitEdit), findsOneWidget);
  });

  testWidgets('서버가 거절하면(VISIT_NOT_YET) 문구를 보이고, 화면을 다시 불러온다', (tester) async {
    final server = _Server();
    server.backend.routes['POST /v1/shops/3/visits/transitions'] = (o, b) =>
        const FakeResponse(
          statusCode: 409,
          data: {'code': 'VISIT_NOT_YET', 'message': 'x'},
        );
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);
    setup.adapter.requests.clear();

    await _tap(tester, _button(AppStrings.actionStart));

    expect(find.text('예약한 날부터 할 수 있어요.'), findsOneWidget);
    expect(setup.calls, contains('GET /v1/shops/3/visits/101'));
  });

  testWidgets('노쇼가 일러서 거절되면(VISIT_NOT_YET) 예약 시간이 지나야 한다고 말한다', (tester) async {
    final server = _Server();
    server.backend.routes['POST /v1/shops/3/visits/transitions'] = (o, b) =>
        const FakeResponse(
          statusCode: 409,
          data: {'code': 'VISIT_NOT_YET', 'message': 'x'},
        );
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await _tap(tester, _button(AppStrings.actionNoShow));
    await _tap(tester, _button(AppStrings.actionNoShow).last); // 묻는 시트의 [노쇼]

    expect(find.text('예약 시간이 지나야 노쇼로 바꿀 수 있어요.'), findsOneWidget);
    expect(find.text('예약한 날부터 할 수 있어요.'), findsNothing);
  });

  testWidgets('보내는 동안 버튼과 ··· 를 막아 한 번만 보낸다', (tester) async {
    final server = _Server();
    final gate = Completer<FakeResponse>();
    server.backend.routes['POST /v1/shops/3/visits/transitions'] = (o, b) =>
        gate.future;
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await tester.tap(_button(AppStrings.actionStart));
    await tester.pump();
    expect(
      tester.widget<AppButton>(_button(AppStrings.actionNoShow)).onPressed,
      isNull,
    );
    await tester.tap(find.bySemanticsLabel(AppStrings.more));
    await tester.pump();
    expect(find.text(AppStrings.actionCompleteNow), findsNothing);
    gate.complete(
      FakeResponse(
        statusCode: 200,
        data: {
          'visits': [visitJson(status: 'in_progress')],
        },
      ),
    );
    await settle(tester);

    expect(setup.calls.where((c) => c.endsWith('/transitions')), hasLength(1));
  });

  testWidgets('[완료]를 빠르게 두 번 눌러도 기록 화면은 한 장이다', (tester) async {
    final server = _Server(status: 'in_progress');
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await tester.tap(_button(AppStrings.actionComplete));
    await tester.tap(_button(AppStrings.actionComplete));
    await settle(tester);

    expect(find.byKey(ScreenKeys.visitRecord), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel(AppStrings.back));
    expect(find.byKey(ScreenKeys.visitRecord), findsNothing);
    expect(find.byKey(ScreenKeys.visitDetail), findsOneWidget);
  });

  testWidgets('함께 온 아이를 누르면 그 방문으로 바꿔 끼운다', (tester) async {
    final server = _Server(withBori: true);
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await _tap(tester, find.text('보리'));

    expect(setup.calls, contains('GET /v1/shops/3/visits/102'));
    expect(find.byKey(ScreenKeys.visitDetail), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel(AppStrings.back));
    expect(find.byKey(ScreenKeys.visitDetail), findsNothing);
  });

  testWidgets('익명화한 고객의 방문은 "삭제된 고객"으로 보인다', (tester) async {
    final server = _Server();
    server.backend.routes['GET /v1/shops/3/visits/101'] = (o, b) {
      final v = visitJson(
        customer: visitCustomerJson(name: null, phoneMasked: null),
        pet: visitPetJson(name: null),
        status: 'completed',
      );
      return FakeResponse(
        statusCode: 200,
        data: visitDetailJson(visit: v, previousVisit: null),
      );
    };
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    expect(find.text('말티푸, 4.2kg'), findsOneWidget);
    expect(
      find.text(AppStrings.ownerLine(AppStrings.deletedCustomer)),
      findsOneWidget,
    );
    expect(
      _line(AppStrings.none, AppStrings.noShowCount(0)),
      findsOneWidget,
    );
  });

  testWidgets('서버 오류로 불러오지 못하면 다시 시도할 수 있고 뒤로 갈 수 있다', (tester) async {
    var fail = true;
    final server = _Server();
    final ok = server.backend.routes['GET /v1/shops/3/visits/101']!;
    server.backend.routes['GET /v1/shops/3/visits/101'] = (o, b) =>
        fail ? const FakeResponse(statusCode: 503, data: 'x') : ok(o, b);
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);
    expect(find.textContaining('잠시 문제가 생겼어요'), findsOneWidget);
    expect(find.bySemanticsLabel(AppStrings.back), findsOneWidget);

    fail = false;
    await _tap(tester, _button(AppStrings.retry));

    expect(find.text('두부'), findsOneWidget);
  });

  testWidgets('지워진 방문(404)이면 [다시 시도] 대신 [돌아가기]로 앞 화면에 돌아간다', (tester) async {
    final server = _Server();
    server.backend.routes['GET /v1/shops/3/visits/101'] = (o, b) =>
        const FakeResponse(
          statusCode: 404,
          data: {'code': 'VISIT_NOT_FOUND', 'message': 'x'},
        );
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);
    expect(find.text('방문을 찾을 수 없어요.'), findsOneWidget);
    expect(_button(AppStrings.retry), findsNothing);

    await _tap(tester, _button(AppStrings.goBack));

    expect(find.byKey(ScreenKeys.visitDetail), findsNothing);
  });

  testWidgets('당겨서 새로고침하면 다시 읽고, 실패하면 내용은 두고 위에 띠를 보인다', (tester) async {
    var fail = false;
    var reads = 0;
    final server = _Server();
    final ok = server.backend.routes['GET /v1/shops/3/visits/101']!;
    server.backend.routes['GET /v1/shops/3/visits/101'] = (o, b) {
      reads++;
      return fail ? const FakeResponse(statusCode: 503, data: 'x') : ok(o, b);
    };
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    fail = true;
    // '두부'는 오버레이 이름 카드(IgnorePointer) 안이라 히트테스트 경고가 난다 — 카드 밖 글자를 당긴다.
    await tester.fling(
      find.text(AppStrings.menuLabel),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();

    expect(reads, 2);
    expect(find.text('두부'), findsOneWidget);
    expect(find.text('잠시 문제가 생겼어요. 조금 뒤에 다시 해 주세요.'), findsOneWidget);
  });

  testWidgets('방문 상세 골든', (tester) async {
    final server = _Server(withBori: true);
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);
    tester.view.physicalSize = const Size(390, 1000);
    await tester.pumpAndSettle();

    await expectLater(
      find.byKey(ScreenKeys.visitDetail),
      matchesGoldenFile('goldens/visit_detail.png'),
    );
  });

  testWidgets('다음 예약 시트 골든', (tester) async {
    final server = _Server(status: 'in_progress');
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);
    await _tap(tester, _button(AppStrings.actionComplete));
    await _tap(tester, _button(AppStrings.completeWithoutRecord));
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();

    await expectLater(
      find
          .ancestor(
            of: find.text(AppStrings.completeTitle),
            matching: find.byType(AppCard),
          )
          .first,
      matchesGoldenFile('goldens/next_reservation_sheet.png'),
    );
  });
  group('미용 기록(④)', () {
    Map<String, dynamic> filled() => recordJson(
      weightKg: 4.2,
      careNote: '발바닥 각질',
      internalNote: '예민함',
      paymentMethod: 'transfer',
      totalAmount: 50000,
      items: [
        {'menu_id': 4, 'name': '전체 미용', 'amount': 55000},
      ],
      media: [
        recordMediaJson(mediaId: 51, phase: 'before'),
        recordMediaJson(mediaId: 52, phase: 'after'),
      ],
    );

    ({CustomerTestSetup setup, FakeMediaImages images, FakeUploadQueue queue})
    build(
      _Server server, {
      String role = 'owner',
      List<UploadJob> uploads = const [],
    }) {
      final images = FakeMediaImages();
      final queue = FakeUploadQueue(uploads);
      final setup = CustomerTestSetup(
        server.backend.call,
        role: role,
        overrides: [
          ..._today,
          mediaImagesProvider.overrideWithValue(images),
          uploadQueueProvider.overrideWith(() => queue),
          mediaPickerProvider.overrideWithValue(
            FakeMediaPicker(taken: '/camera/c.jpg'),
          ),
        ],
      );
      addTearDown(setup.container.dispose);
      return (setup: setup, images: images, queue: queue);
    }

    testWidgets('기록이 있으면 대표 사진(후)·사진 줄·오늘의 케어를 보이고, [기록 수정]은 기록 화면을 연다', (
      tester,
    ) async {
      final server = _Server(status: 'completed')..record = filled();
      final app = build(server);
      await _open(tester, app.setup);

      expect(app.images.urls, contains(contains('display/shops/3/52.jpg')));
      expect(find.bySemanticsLabel('전 사진 1'), findsOneWidget);
      expect(find.bySemanticsLabel('후 사진 1'), findsOneWidget);
      expect(_line('전체 미용', '55,000원'), findsOneWidget);
      expect(_line(AppStrings.weightLabel, '4.2kg'), findsOneWidget);
      expect(
        find.descendant(
          of: _line(AppStrings.totalLabel, '50,000원'),
          matching: find.text(AppStrings.paymentTransfer),
        ),
        findsOneWidget,
      );
      expect(find.text('발바닥 각질'), findsOneWidget);
      expect(
        find.text('${AppStrings.internalNoteLabel}: 예민함'),
        findsOneWidget,
      );

      await _tap(tester, _button(AppStrings.editRecord));
      expect(find.byKey(ScreenKeys.visitRecord), findsOneWidget);
      expect(_button(AppStrings.completeWithRecord), findsNothing);
    });

    testWidgets('넘기기는 대표 사진(후)부터 표시용으로 보이고, 가운데 사진을 누르면 그 사진의 크게 보기를 연다', (
      tester,
    ) async {
      final server = _Server(status: 'completed')..record = filled();
      final app = build(server);
      await _open(tester, app.setup);

      expect(find.text('01 / 02'), findsOneWidget);
      expect(app.images.urls, contains(contains('display/shops/3/52.jpg')));
      expect(app.images.urls, contains(contains('display/shops/3/51.jpg')));

      await _tap(
        tester,
        find.bySemanticsLabel(AppStrings.openPhotoLabel('후', 1)),
      );

      expect(find.byKey(ScreenKeys.photoViewer), findsOneWidget);
      expect(find.bySemanticsLabel('후, 1 / 2'), findsOneWidget);

      // 옆 사진(전)은 한 번 누르면 넘어가고, 다시 누르면 그 사진부터 연다.
      await _tap(tester, find.bySemanticsLabel(AppStrings.back));
      final before = find.bySemanticsLabel(AppStrings.openPhotoLabel('전', 1));
      await _tap(tester, before);
      expect(find.text('02 / 02'), findsOneWidget);
      await _tap(tester, before);
      expect(find.bySemanticsLabel('전, 2 / 2'), findsOneWidget);
    });

    testWidgets('미용 중이면 기록이 없어도 사진 줄과 [기록 쓰기]가 있고, 사진 추가는 전 사진으로 대기열에 넣는다', (
      tester,
    ) async {
      final app = build(_Server(status: 'in_progress'));
      await _open(tester, app.setup);
      expect(_button(AppStrings.writeRecord), findsOneWidget);

      await _tap(tester, find.bySemanticsLabel(AppStrings.addPhoto));
      await _tap(tester, _button(AppStrings.takePhoto));

      expect(app.queue.added.single.phase, MediaPhase.before);
      expect(app.queue.added.single.sources, ['/camera/c.jpg']);
    });

    testWidgets(
      '사진 30장(붙은 것과 대기열)과 영상 3편이 다 차면 사진 추가는 시트 없이 한도 문구만 보인다(카메라도 막힌다)',
      (tester) async {
        final server = _Server(status: 'in_progress')
          ..record = recordJson(
            media: [
              for (var i = 0; i < 29; i++)
                recordMediaJson(mediaId: 100 + i, sortOrder: i),
              for (var i = 0; i < 3; i++)
                recordMediaJson(
                  mediaId: 200 + i,
                  sortOrder: 29 + i,
                  kind: 'video',
                ),
            ],
          );
        final app = build(
          server,
          uploads: [
            const UploadJob(
              id: 'j1',
              userId: 1,
              shopId: 3,
              visitId: 101,
              phase: MediaPhase.before,
              stage: UploadStage.prepared,
            ),
          ],
        );
        await _open(tester, app.setup);

        await _tap(tester, find.bySemanticsLabel(AppStrings.addPhoto));

        expect(find.text('방문 하나에 넣을 수 있는 사진 30장이나 영상 3개를 넘었어요.'), findsOneWidget);
        expect(_button(AppStrings.takePhoto), findsNothing);
        expect(app.queue.added, isEmpty);
      },
    );

    testWidgets('사진만 붙은 기록(대기열이 만든 것)은 케어 카드 없이 [기록 쓰기]다', (tester) async {
      final server = _Server(status: 'in_progress')
        ..record = recordJson(media: [recordMediaJson()]);
      final app = build(server);
      await _open(tester, app.setup);

      expect(find.bySemanticsLabel('전 사진 1'), findsOneWidget);
      expect(find.textContaining(AppStrings.todayCareLabel), findsNothing);
      expect(_button(AppStrings.writeRecord), findsOneWidget);
    });

    testWidgets('예약됨이면 사진 줄도 기록 버튼도 없다', (tester) async {
      final app = build(_Server());
      await _open(tester, app.setup);

      expect(find.bySemanticsLabel(AppStrings.addPhoto), findsNothing);
      expect(_button(AppStrings.writeRecord), findsNothing);
      expect(find.textContaining(AppStrings.todayCareLabel), findsNothing);
    });

    testWidgets('사장은 ··· 로 확인을 거쳐 기록을 삭제한다', (tester) async {
      final server = _Server(status: 'completed')..record = filled();
      final app = build(server);
      await _open(tester, app.setup);

      await _more(tester, AppStrings.deleteRecord);
      expect(find.text(AppStrings.deleteRecordConfirm), findsOneWidget);
      await _tap(tester, _button(AppStrings.deleteRecord));

      expect(app.setup.calls, contains('DELETE /v1/shops/3/visits/101/record'));
      expect(find.text('발바닥 각질'), findsNothing);
      expect(_button(AppStrings.writeRecord), findsOneWidget);
    });

    testWidgets('직원의 ··· 에는 기록 삭제가 없다(record:delete 는 사장만)', (tester) async {
      final server = _Server(status: 'completed')..record = filled();
      final app = build(server, role: 'staff');
      await _open(tester, app.setup);

      await _tap(tester, find.bySemanticsLabel(AppStrings.more));
      expect(find.text(AppStrings.deleteRecord), findsNothing);
      expect(find.text(AppStrings.actionRevert), findsOneWidget);
    });
  });

  group('알림장(⑤)', () {
    // 가짜 서버가 주는 링크의 주소(픽스처의 가짜 주소).
    final url = reportLinkJson(live: true)['url'] as String;
    const revertBlocked = '알림장을 보낸 방문이에요. 링크를 먼저 끊어 주세요.';

    /// 완료한 방문 101 — 기록(케어 메모)이 있고 알림장은 아직 안 보냈다.
    _Server done() =>
        _Server(status: 'completed')..record = recordJson(careNote: '발바닥 각질');

    /// 알림장을 보낸 방문 — 링크가 살아 있다.
    _Server sent({
      String? firstViewedAt,
      String? expiresAt = '2026-11-01T15:30:00+09:00',
    }) => done()
      ..report = reportLinkJson(
        live: true,
        firstViewedAt: firstViewedAt,
        expiresAt: expiresAt,
      );

    Future<CustomerTestSetup> open(
      WidgetTester tester,
      _Server server, {
      String role = 'owner',
    }) async {
      final setup = CustomerTestSetup(
        server.backend.call,
        role: role,
        overrides: _today,
      );
      addTearDown(setup.container.dispose);
      await _open(tester, setup);
      return setup;
    }

    testWidgets('완료한 방문에 기록이 있으면 "아직 안 보냄"과 [알림장 보내기]가 있고, 누르면 미리보기를 연다', (
      tester,
    ) async {
      await open(tester, done());

      expect(find.text('알림장'), findsOneWidget);
      expect(find.text('아직 안 보냄'), findsOneWidget);
      expect(find.text(AppStrings.statusCompleted), findsOneWidget);
      expect(find.text('아직 안 열었어요'), findsNothing);
      expect(_button(AppStrings.reportShareAgain), findsNothing);

      await _tap(tester, _button(AppStrings.reportStart));

      expect(find.byKey(ScreenKeys.reportPreview), findsOneWidget);
      expect(_button(AppStrings.reportSend), findsOneWidget);
    });

    testWidgets('기록이 없는 완료 방문에는 [알림장 보내기]가 없고 안내 한 줄이 있다', (tester) async {
      await open(tester, _Server(status: 'completed'));

      expect(find.text('알림장'), findsOneWidget);
      expect(find.text('기록을 쓰면 보낼 수 있어요'), findsOneWidget);
      expect(find.text('아직 안 보냄'), findsNothing);
      expect(_button(AppStrings.reportStart), findsNothing);
    });

    for (final status in ['in_progress', 'reserved']) {
      testWidgets('미용 중·예약됨에는 알림장 줄이 없다 — $status', (tester) async {
        final server = _Server(status: status);
        // 미용 중에는 기록이 있어도 보낼 수 없다.
        if (status == 'in_progress') server.record = recordJson(careNote: '메모');
        await open(tester, server);

        expect(find.byKey(ScreenKeys.visitDetail), findsOneWidget);
        expect(find.text('알림장'), findsNothing);
        expect(_button(AppStrings.reportStart), findsNothing);
      });
    }

    testWidgets('보낸 방문은 이름 카드에 "완료"와 "알림장 보냄"이 있고, 아직 안 열었으면 "아직 안 열었어요"와 기간을 보인다', (
      tester,
    ) async {
      await open(tester, sent());

      expect(_whoCard(tester).sublist(2), [AppStrings.statusCompleted, AppStrings.reportSentMark]);
      expect(find.text('아직 안 열었어요'), findsOneWidget);
      expect(find.text('11월 1일까지 볼 수 있어요.'), findsOneWidget);
      expect(find.byIcon(Icons.check), findsNothing);
      // "알림장" 줄과 [알림장 보내기] 대신 확인 카드와 [다시 공유]다.
      expect(find.text('알림장'), findsNothing);
      expect(_button(AppStrings.reportStart), findsNothing);
      expect(_button(AppStrings.reportShareAgain), findsOneWidget);
    });

    testWidgets('보호자가 열었으면 "보호자가 확인했어요"와 처음 연 시각을 보인다', (tester) async {
      await open(tester, sent(firstViewedAt: '2026-10-02T15:20:00+09:00'));

      expect(find.text('보호자가 확인했어요'), findsOneWidget);
      expect(_line('보호자가 확인했어요', '15:20'), findsOneWidget);
      expect(find.text('11월 1일까지 볼 수 있어요.'), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);
      expect(find.text('아직 안 열었어요'), findsNothing);
    });

    testWidgets('처음 연 날이 오늘이 아니면 날짜도 붙인다', (tester) async {
      // 오늘은 10월 2일이다.
      await open(tester, sent(firstViewedAt: '2026-10-01T09:05:00+09:00'));

      expect(_line('보호자가 확인했어요', '10월 1일 목 09:05'), findsOneWidget);
    });

    testWidgets('기간이 없으면 "계속 볼 수 있어요"', (tester) async {
      await open(tester, sent(expiresAt: null));

      expect(find.text('아직 안 열었어요'), findsOneWidget);
      expect(find.text('계속 볼 수 있어요.'), findsOneWidget);
      expect(find.textContaining('까지 열려요'), findsNothing);
    });

    testWidgets('[다시 공유]는 서버를 부르지 않고 읽은 주소를 공유 시트에 넘긴다', (tester) async {
      final setup = await open(tester, sent());
      final before = [...setup.calls];
      final button = _button(AppStrings.reportShareAgain);

      await _tap(tester, button);

      expect(setup.calls, before);
      expect(setup.shareSheet.shared.single, url);
      // 공유 시트가 붙을 자리는 버튼의 화면 사각형이다(아이패드의 말풍선).
      final origin = setup.shareSheet.origins.single;
      expect(origin.isEmpty, isFalse);
      expect(origin, tester.getRect(button));
    });

    for (final error in <Exception>[
      PlatformException(code: 'NO_VIEW'),
      MissingPluginException(),
    ]) {
      testWidgets('[다시 공유]가 실패하면 안내를 보인다 — ${error.runtimeType}', (
        tester,
      ) async {
        final setup = await open(tester, sent());
        setup.shareSheet.error = error;

        await _tap(tester, _button(AppStrings.reportShareAgain));

        expect(find.text('공유 창을 열지 못했어요. 다시 눌러 주세요.'), findsOneWidget);
        expect(find.byKey(ScreenKeys.visitDetail), findsOneWidget);
      });
    }

    testWidgets('··· 의 [보낼 사진 고르기]는 미리보기를 고르기 모드로 연다', (tester) async {
      await open(tester, sent());

      await _more(tester, AppStrings.reportPickMedia);

      expect(find.byKey(ScreenKeys.reportPreview), findsOneWidget);
      expect(_button(AppStrings.save), findsOneWidget);
      expect(_button(AppStrings.reportSend), findsNothing);
    });

    testWidgets('[링크 끊기]는 한 번 묻고 끊은 뒤 "아직 안 보냄"으로 돌아온다', (tester) async {
      // 끊기는 record:write 라 직원도 한다.
      final setup = await open(tester, sent(), role: 'staff');

      await _more(tester, AppStrings.reportRevoke);
      expect(find.text('보호자가 이 알림장을 더는 볼 수 없어요.'), findsOneWidget);
      expect(setup.calls, isNot(contains('DELETE $_reportPath')));
      await _tap(tester, _button(AppStrings.reportRevoke));

      expect(
        setup.calls.where((c) => c == 'DELETE $_reportPath'),
        hasLength(1),
      );
      expect(find.text('아직 안 보냄'), findsOneWidget);
      expect(find.text(AppStrings.statusCompleted), findsOneWidget);
      expect(_button(AppStrings.reportStart), findsOneWidget);
      expect(_button(AppStrings.reportShareAgain), findsNothing);
    });

    testWidgets('확인 시트를 닫으면 끊지 않는다', (tester) async {
      final setup = await open(tester, sent());

      await _more(tester, AppStrings.reportRevoke);
      await _tap(tester, _button(AppStrings.cancel));
      await _more(tester, AppStrings.reportRevoke);
      await tester.tapAt(const Offset(10, 10));
      await settle(tester);

      expect(setup.calls, isNot(contains('DELETE $_reportPath')));
      expect(find.text(AppStrings.reportSentMark), findsOneWidget);
    });

    testWidgets('끊는 동안에는 [다시 공유]와 ··· 를 막아 한 번만 보낸다', (tester) async {
      final server = sent();
      final gate = Completer<FakeResponse>();
      server.backend.routes['DELETE $_reportPath'] = (o, b) => gate.future;
      final setup = await open(tester, server);

      await _more(tester, AppStrings.reportRevoke);
      await _tap(tester, _button(AppStrings.reportRevoke));
      expect(
        tester
            .widget<AppButton>(_button(AppStrings.reportShareAgain))
            .onPressed,
        isNull,
      );
      await tester.tap(find.bySemanticsLabel(AppStrings.more));
      await tester.pump();
      expect(find.text(AppStrings.reportRevoke), findsNothing);
      server.report = reportLinkJson();
      gate.complete(const FakeResponse(statusCode: 204));
      await settle(tester);

      expect(
        setup.calls.where((c) => c == 'DELETE $_reportPath'),
        hasLength(1),
      );
      expect(find.text('아직 안 보냄'), findsOneWidget);
    });

    testWidgets('안 보낸 방문의 ··· 에는 [보낼 사진 고르기]·[링크 끊기]가 없다', (tester) async {
      await open(tester, done());

      await _tap(tester, find.bySemanticsLabel(AppStrings.more));

      expect(find.text(AppStrings.actionRevert), findsOneWidget);
      expect(find.text(AppStrings.reportPickMedia), findsNothing);
      expect(find.text(AppStrings.reportRevoke), findsNothing);
    });

    testWidgets(
      '알림장을 보낸 방문을 되돌리면(409 VISIT_REPORT_SENT) "…링크를 먼저 끊어 주세요."를 보인다',
      (tester) async {
        final server = sent();
        server.backend.routes['POST /v1/shops/3/visits/transitions'] = (o, b) =>
            const FakeResponse(
              statusCode: 409,
              data: {'code': 'VISIT_REPORT_SENT', 'message': 'x'},
            );
        await open(tester, server);

        await _more(tester, AppStrings.actionRevert);

        expect(find.text(revertBlocked), findsOneWidget);
        expect(find.text(AppStrings.reportSentMark), findsOneWidget);
      },
    );

    testWidgets('알림장을 보낸 방문의 기록 삭제도(409 VISIT_REPORT_SENT) 같은 문구를 보인다', (
      tester,
    ) async {
      final server = sent();
      server.backend.routes['DELETE /v1/shops/3/visits/101/record'] = (o, b) =>
          const FakeResponse(
            statusCode: 409,
            data: {'code': 'VISIT_REPORT_SENT', 'message': 'x'},
          );
      await open(tester, server);

      await _more(tester, AppStrings.deleteRecord);
      await _tap(tester, _button(AppStrings.deleteRecord));

      expect(find.text(revertBlocked), findsOneWidget);
      expect(find.text('발바닥 각질'), findsOneWidget);
    });

    testWidgets(
      '그 사이 닫힌 링크를 끊으면(404 REPORT_NOT_FOUND) 문구를 보이고 "아직 안 보냄"으로 돌아온다',
      (tester) async {
        final server = sent();
        // 다른 기기에서 이미 끊었다 — 화면이 읽은 뒤에 링크가 없어졌다.
        server.backend.routes['DELETE $_reportPath'] = (o, b) {
          server.report = reportLinkJson();
          return const FakeResponse(
            statusCode: 404,
            data: {'code': 'REPORT_NOT_FOUND', 'message': 'x'},
          );
        };
        await open(tester, server);

        await _more(tester, AppStrings.reportRevoke);
        await _tap(tester, _button(AppStrings.reportRevoke));

        expect(find.text('지금은 볼 수 없는 알림장이에요.'), findsOneWidget);
        expect(find.text('아직 안 보냄'), findsOneWidget);
        expect(_button(AppStrings.reportShareAgain), findsNothing);
      },
    );

    testWidgets('결제를 적은 방문의 이름 카드에 "결제 완료"가 붙는다(⑬)', (tester) async {
      await open(tester, sent()..paid = true);

      expect(_whoCard(tester).sublist(2), [
        AppStrings.statusCompleted,
        AppStrings.paidMark,
        AppStrings.reportSentMark,
      ]);
    });

    testWidgets('하루 마무리에서 넘긴 방문은 "보내지 않기로 했어요"와 [되돌리기] — 누르면 되돌리고 다시 읽는다(⑬)', (
      tester,
    ) async {
      final server = done()..reportSkipped = true;
      final setup = await open(tester, server);

      expect(find.text(AppStrings.reportSkipped), findsOneWidget);
      expect(find.text(AppStrings.reportNotSent), findsNothing);
      await _tap(tester, _button(AppStrings.reportUnskip));

      expect(
        setup.calls.where((c) => c == 'DELETE /v1/shops/3/visits/101/report-skip'),
        hasLength(1),
      );
      expect(find.text(AppStrings.reportSkipped), findsNothing);
      expect(find.text(AppStrings.reportNotSent), findsOneWidget);
    });

    testWidgets('되돌리기가 실패하면 문구를 보이고 그대로 둔다', (tester) async {
      final server = done()..reportSkipped = true;
      server.backend.routes['DELETE /v1/shops/3/visits/101/report-skip'] = (o, b) =>
          const FakeResponse(statusCode: 500, data: {'code': 'INTERNAL', 'message': 'x'});
      await open(tester, server);

      await _tap(tester, _button(AppStrings.reportUnskip));

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text(AppStrings.reportSkipped), findsOneWidget);
    });

    testWidgets('알림장을 보내기 전 골든', (tester) async {
      await open(tester, done());

      await expectLater(
        find.byKey(ScreenKeys.visitDetail),
        matchesGoldenFile('goldens/visit_detail_report_unsent.png'),
      );
    });

    testWidgets('알림장을 보낸 뒤 골든 — 보호자가 확인함', (tester) async {
      await open(tester, sent(firstViewedAt: '2026-10-02T15:20:00+09:00'));

      await expectLater(
        find.byKey(ScreenKeys.visitDetail),
        matchesGoldenFile('goldens/visit_detail_report_sent.png'),
      );
    });
  });

  group('알림톡 내역(⑥-2)', () {
    const listPath = '/v1/shops/3/visits/101/notifications';
    const resendPath = '$listPath/confirm/resend';

    FakeResponse error(int status, String code) =>
        FakeResponse(statusCode: status, data: {'code': code, 'message': 'x'});

    /// 내역을 [rows]로 답하는 서버를 열고 방문 상세를 띄운다. [rows]를 바꾸면 다음 조회에 반영된다.
    Future<(CustomerTestSetup, _Server, List<Map<String, dynamic>>)> open(
      WidgetTester tester,
      List<Map<String, dynamic>> rows, {
      String role = 'owner',
      Map<String, FakeHandler> routes = const {},
    }) async {
      final server = _Server();
      server.backend.routes.addAll({
        'GET $listPath': (o, b) =>
            FakeResponse(statusCode: 200, data: {'items': rows}),
        ...routes,
      });
      final setup = CustomerTestSetup(
        server.backend.call,
        overrides: _today,
        role: role,
      );
      addTearDown(setup.container.dispose);
      await _open(tester, setup);
      return (setup, server, rows);
    }

    int reads(CustomerTestSetup setup) =>
        setup.calls.where((call) => call == 'GET $listPath').length;

    Map<String, dynamic> failed(
      int id, {
      String errorKind = 'transient',
      String? shareText,
    }) => notificationMessageJson(
      messageId: id,
      status: 'failed',
      errorKind: errorKind,
      shareText: shareText,
    );

    testWidgets('내역이 없으면 알림톡 블록이 없다', (tester) async {
      await open(tester, []);

      expect(find.text('알림톡'), findsNothing);
      expect(find.byKey(ScreenKeys.visitDetail), findsOneWidget);
    });

    testWidgets('줄마다 종류와 상태를 한 줄로 보인다', (tester) async {
      await open(tester, [
        notificationMessageJson(
          messageId: 5,
          kind: 'reminder',
          status: 'scheduled',
          scheduledAt: '2026-10-03T18:00:00+09:00',
        ),
        notificationMessageJson(
          messageId: 4,
          kind: 'report',
          status: 'accepted',
        ),
        notificationMessageJson(
          messageId: 3,
          kind: 'change',
          status: 'sending',
        ),
        notificationMessageJson(
          messageId: 2,
          kind: 'cancel',
          status: 'fallback_sent',
          sentAt: '2026-10-01T09:05:00+09:00',
        ),
        notificationMessageJson(
          messageId: 1,
          status: 'sent',
          sentAt: '2026-10-02T14:02:00+09:00',
        ),
      ]);

      expect(find.text('알림톡'), findsOneWidget);
      expect(_line('전날 안내', '10월 3일 토 18:00 예정'), findsOneWidget);
      expect(_line('알림장', '보내는 중'), findsOneWidget);
      expect(_line('예약 변경', '보내는 중'), findsOneWidget);
      expect(_line('예약 취소', '10월 1일 목 09:05에 문자로 보냄'), findsOneWidget);
      expect(_line('예약 접수', '14:02에 보냄'), findsOneWidget);
    });

    testWidgets('실패한 줄은 일시·영구에 따라 사유가 다르다', (tester) async {
      await open(tester, [
        notificationMessageJson(
          messageId: 2,
          kind: 'next_visit',
          status: 'failed',
          errorKind: 'permanent',
        ),
        failed(1),
      ]);

      expect(
        _line('다음 예약 제안', '못 보냈어요. 알림톡을 받을 수 없는 번호예요'),
        findsOneWidget,
      );
      expect(_line('예약 접수', '못 보냈어요. 잠시 문제가 있었어요'), findsOneWidget);
    });

    testWidgets('취소된 줄은 보이지 않고 그것뿐이면 블록도 없다', (tester) async {
      await open(tester, [
        notificationMessageJson(
          messageId: 1,
          kind: 'reminder',
          status: 'canceled',
        ),
      ]);

      expect(find.text('알림톡'), findsNothing);
      expect(find.textContaining('전날 안내'), findsNothing);
    });

    testWidgets('내역을 읽지 못해도 방문 상세는 보이고 블록만 없다', (tester) async {
      await open(
        tester,
        [],
        routes: {'GET $listPath': (o, b) => error(500, 'INTERNAL')},
      );

      expect(find.text('두부'), findsOneWidget);
      expect(find.text('알림톡'), findsNothing);
    });

    testWidgets('모르는 종류의 줄만 빠지고 상세는 보인다', (tester) async {
      await open(tester, [
        notificationMessageJson(messageId: 2, kind: 'brand_new'),
        notificationMessageJson(
          messageId: 1,
          sentAt: '2026-10-02T14:02:00+09:00',
        ),
      ]);

      expect(find.text('두부'), findsOneWidget);
      expect(_line('예약 접수', '14:02에 보냄'), findsOneWidget);
      expect(find.textContaining('brand_new'), findsNothing);
    });

    testWidgets('일시 실패의 가장 최근 줄에만 다시 보내기가 있다', (tester) async {
      await open(tester, [failed(2), failed(1)]);

      expect(find.textContaining('못 보냈어요'), findsNWidgets(2));
      expect(_button(AppStrings.notificationResend), findsOneWidget);
    });

    testWidgets('다시 보내기는 재발송하고 보내는 중을 거쳐 보냄으로 바뀐다', (tester) async {
      late List<Map<String, dynamic>> rows;
      final (setup, _, shown) = await open(
        tester,
        [failed(1)],
        routes: {
          'POST $resendPath': (o, b) {
            rows.insert(
              0,
              notificationMessageJson(messageId: 9, status: 'sending'),
            );
            return FakeResponse(statusCode: 201, data: {'message_id': 9});
          },
          'GET /v1/shops/3/notifications/9': (o, b) {
            rows[0] = notificationMessageJson(
              messageId: 9,
              status: 'sent',
              sentAt: '2026-10-02T14:10:00+09:00',
            );
            return FakeResponse(statusCode: 200, data: rows[0]);
          },
        },
      );
      rows = shown;

      await _tap(tester, _button(AppStrings.notificationResend));

      expect(setup.calls.where((c) => c == 'POST $resendPath').length, 1);
      expect(_line('예약 접수', '보내는 중'), findsOneWidget);
      // 옛 실패 줄은 더는 가장 최근 줄이 아니다 — 단추가 없다.
      expect(_button(AppStrings.notificationResend), findsNothing);

      await tester.pump(const Duration(seconds: 1));
      await settle(tester);

      expect(_line('예약 접수', '14:10에 보냄'), findsOneWidget);
    });

    testWidgets('직원도 다시 보내기를 누를 수 있다', (tester) async {
      final (setup, _, _) = await open(
        tester,
        [failed(1)],
        role: 'staff',
        routes: {
          'POST $resendPath': (o, b) =>
              FakeResponse(statusCode: 201, data: {'message_id': 9}),
          'GET /v1/shops/3/notifications/9': (o, b) => FakeResponse(
            statusCode: 200,
            data: notificationMessageJson(messageId: 9, status: 'sent'),
          ),
        },
      );

      await _tap(tester, _button(AppStrings.notificationResend));
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);

      expect(setup.calls, contains('POST $resendPath'));
    });

    testWidgets('재발송이 404 면 문구를 알리고 블록을 다시 읽는다', (tester) async {
      final (setup, _, _) = await open(
        tester,
        [failed(1)],
        routes: {
          'POST $resendPath': (o, b) =>
              error(404, 'NOTIFICATION_MESSAGE_NOT_FOUND'),
        },
      );
      final before = reads(setup);

      await _tap(tester, _button(AppStrings.notificationResend));

      expect(find.text('다시 보낼 알림을 찾지 못했어요. 새로 불러왔어요.'), findsOneWidget);
      expect(reads(setup), before + 1);
    });

    testWidgets('재발송이 409 면 이미 보내는 중이에요를 알린다', (tester) async {
      await open(
        tester,
        [failed(1)],
        routes: {
          'POST $resendPath': (o, b) =>
              error(409, 'NOTIFICATION_ALREADY_PENDING'),
        },
      );

      await _tap(tester, _button(AppStrings.notificationResend));

      expect(find.text('이미 보내는 중이에요.'), findsOneWidget);
    });

    testWidgets('영구 실패는 다른 방법으로 보내기가 문안을 공유 시트에 넘긴다', (tester) async {
      final (setup, _, _) = await open(tester, [
        failed(1, errorKind: 'permanent', shareText: '[Hiss Haus] 가짜 문안'),
      ]);
      final before = [...setup.calls];
      final button = _button(AppStrings.notificationShareInstead);

      expect(_button(AppStrings.notificationResend), findsNothing);
      await _tap(tester, button);

      expect(setup.shareSheet.shared.single, '[Hiss Haus] 가짜 문안');
      expect(setup.shareSheet.origins.single, tester.getRect(button));
      expect(setup.calls, before);
    });

    testWidgets('문안이 없는 영구 실패에는 단추가 없다', (tester) async {
      await open(tester, [failed(1, errorKind: 'permanent')]);

      expect(find.textContaining('못 보냈어요'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is AppButton &&
              (w.label == AppStrings.notificationShareInstead ||
                  w.label == AppStrings.notificationResend),
        ),
        findsNothing,
      );
    });

    testWidgets('공유 시트가 실패하면 안내를 보인다', (tester) async {
      final (setup, _, _) = await open(tester, [
        failed(1, errorKind: 'permanent', shareText: '가짜 문안'),
      ]);
      setup.shareSheet.error = PlatformException(code: 'NO_VIEW');

      await _tap(tester, _button(AppStrings.notificationShareInstead));

      expect(find.text(AppStrings.reportShareAgainFailed), findsOneWidget);
    });

    testWidgets('당겨 새로고침하면 상세와 내역을 둘 다 다시 읽는다', (tester) async {
      final (setup, _, _) = await open(tester, [
        notificationMessageJson(
          messageId: 1,
          sentAt: '2026-10-02T14:02:00+09:00',
        ),
      ]);
      final before = reads(setup);
      final detailBefore = setup.calls
          .where((c) => c == 'GET /v1/shops/3/visits/101')
          .length;

      await tester.fling(find.text('두부'), const Offset(0, 400), 1000);
      await settle(tester);

      expect(
        setup.calls.where((c) => c == 'GET /v1/shops/3/visits/101').length,
        detailBefore + 1,
      );
      expect(reads(setup), before + 1);
    });

    testWidgets('알림톡 내역 골든', (tester) async {
      await open(tester, [
        notificationMessageJson(
          messageId: 4,
          kind: 'reminder',
          status: 'scheduled',
          scheduledAt: '2026-10-03T18:00:00+09:00',
        ),
        failed(3, errorKind: 'permanent', shareText: '가짜 문안'),
        notificationMessageJson(
          messageId: 2,
          kind: 'change',
          status: 'fallback_sent',
          sentAt: '2026-10-01T09:05:00+09:00',
        ),
      ]);

      await expectLater(
        find.byKey(ScreenKeys.visitDetail),
        matchesGoldenFile('goldens/visit_detail_notifications.png'),
      );
    });
  });

  group('교육 카드', () {
    Future<CustomerTestSetup> open(WidgetTester tester, _Server server) async {
      final setup = CustomerTestSetup(server.backend.call, overrides: _today);
      addTearDown(setup.container.dispose);
      await _open(tester, setup);
      return setup;
    }

    Map<String, dynamic> fullTraining() => trainingJson(
      programId: 5,
      programTitle: '산책 훈련',
      sessionNo: 3,
      goal: '목줄 당기지 않기',
      activities: [
        {'id': 1, 'label': '매트'},
        {'id': 2, 'label': '욕조'},
      ],
      reactions: [
        {'option_id': 11, 'label': '목욕', 'level': 3},
        {'option_id': 12, 'label': '드라이', 'level': 2},
      ],
      tension: 4,
      stopped: true,
      note: '교육 내부 메모',
      nextPlan: '다음엔 산책',
      homework: '집에서 앉아',
    );

    testWidgets('교육 부분이 있는 기록은 교육 카드에 적은 것이 보인다', (tester) async {
      final server = _Server(status: 'completed')
        ..record = recordJson(careNote: '미용 메모', training: fullTraining());
      await open(tester, server);

      expect(find.widgetWithText(AppNameNote, '산책 훈련'), findsOneWidget);
      expect(find.widgetWithText(AppNameNote, AppStrings.trainingSession(3)), findsOneWidget);
      expect(find.text('목줄 당기지 않기'), findsOneWidget);
      expect(find.text('매트, 욕조'), findsOneWidget);
      expect(find.text('4 심함'), findsOneWidget);
      expect(find.text('목욕 3, 드라이 2'), findsOneWidget);
      expect(find.text(AppStrings.trainingStoppedText), findsOneWidget);
      expect(find.text('교육 내부 메모'), findsOneWidget);
      expect(find.text('다음엔 산책'), findsOneWidget);
      expect(find.text('집에서 앉아'), findsOneWidget);
    });

    testWidgets('긴장 정도가 0 이면 0 으로 보인다', (tester) async {
      final server = _Server(status: 'completed')
        ..record = recordJson(training: trainingJson(goal: '앉아', tension: 0));
      await open(tester, server);

      expect(find.text('0 편안함'), findsOneWidget);
    });

    testWidgets('멈추지 않았으면 멈춤 줄이 없다', (tester) async {
      final server = _Server(status: 'completed')
        ..record = recordJson(
          training: trainingJson(goal: '앉아', tension: 2, stopped: false),
        );
      await open(tester, server);

      expect(find.text(AppStrings.trainingStoppedText), findsNothing);
    });

    testWidgets('교육 부분만 있는 기록도 기록 적기가 아니라 기록으로 보인다', (tester) async {
      final server = _Server(status: 'completed')
        ..record = recordJson(training: trainingJson(goal: '앉아'));
      await open(tester, server);

      expect(_button(AppStrings.writeRecord), findsNothing);
      expect(_button(AppStrings.editRecord), findsOneWidget);
      expect(find.text('앉아'), findsOneWidget);
      // 미용 칸이 다 비었으면 줄 없는 빈 카드를 그리지 않는다.
      expect(find.textContaining(AppStrings.todayCareLabel), findsNothing);
    });

    testWidgets('매장이 바꾼 칸 이름으로 보이고 끈 칸은 보이지 않는다', (tester) async {
      final form = trainingFormJson();
      for (final f in form['fields'] as List) {
        final m = f as Map<String, dynamic>;
        if (m['code'] == 'goal') m['label'] = '이번 목표';
        if (m['code'] == 'note') m['hidden'] = true;
      }
      final server = _Server(status: 'completed')
        ..formResponse = FakeResponse(statusCode: 200, data: form)
        ..record = recordJson(
          training: trainingJson(goal: '앉아', note: '숨길 메모', homework: '숙제'),
        );
      await open(tester, server);

      expect(find.text('이번 목표'), findsOneWidget);
      expect(find.text(AppStrings.trainingGoalLabel), findsNothing);
      expect(find.text('앉아'), findsOneWidget);
      expect(find.text('숨길 메모'), findsNothing);
      expect(find.text('숙제'), findsOneWidget);
    });

    testWidgets('양식을 읽지 못해도 기본 이름과 수로 보인다', (tester) async {
      final server = _Server(status: 'completed')
        ..formResponse = const FakeResponse(
          statusCode: 500,
          data: {'code': 'HTTP_ERROR', 'message': 'x'},
        )
        ..record = recordJson(training: trainingJson(tension: 4, note: '메모'));
      await open(tester, server);

      expect(find.text(AppStrings.trainingTensionLabel), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text(AppStrings.trainingNoteLabel), findsOneWidget);
    });

    testWidgets('교육 부분이 없는 기록에는 교육 카드가 없고 양식도 읽지 않는다', (tester) async {
      final server = _Server(status: 'completed')
        ..record = recordJson(careNote: '미용 메모', weightKg: 4.2);
      final setup = await open(tester, server);

      expect(find.byType(VisitTrainingCard), findsNothing);
      expect(setup.calls, isNot(contains('GET /v1/shops/3/training-form')));
    });

    testWidgets('매장 칸의 값은 단위와 함께 보인다', (tester) async {
      final server = _Server(status: 'completed')
        ..record = recordJson(
          careNote: '미용 메모',
          training: trainingJson(goal: '앉아'),
          fieldValues: [
            fieldValueJson(
              fieldId: 1,
              section: 'training',
              label: '쉬는 시간',
              unit: '분',
              number: 10,
            ),
            fieldValueJson(
              fieldId: 2,
              section: 'training',
              label: '간식 줌',
              kind: 'check',
              checked: true,
            ),
            fieldValueJson(
              fieldId: 3,
              section: 'grooming',
              label: '털 길이',
              kind: 'text',
              text: '3mm',
            ),
          ],
        );
      await open(tester, server);

      expect(find.text('쉬는 시간'), findsOneWidget);
      expect(find.text('10분'), findsOneWidget);
      expect(find.text('간식 줌'), findsOneWidget);
      expect(find.text('털 길이'), findsOneWidget);
      expect(find.text('3mm'), findsOneWidget);
    });

    testWidgets('미용 부분의 매장 칸 값만 있으면 머리 없이 값만 보인다', (tester) async {
      final server = _Server(status: 'completed')
        ..record = recordJson(
          careNote: '미용 메모',
          fieldValues: [
            fieldValueJson(
              section: 'grooming',
              label: '털 길이',
              kind: 'text',
              text: '3mm',
            ),
          ],
        );
      await open(tester, server);

      expect(find.text('털 길이'), findsOneWidget);
      expect(find.text('3mm'), findsOneWidget);
      expect(find.text(AppStrings.trainingTitle), findsNothing);
    });
  });

  // 큰 글자 그림(tool/shoot_text_scales.sh) — 보통의 flutter test 에서는 등록되지 않는다.
  scaleShots('2-visit-detail', ScreenKeys.visitDetail, (tester) async {
    final server = _Server(withBori: true);
    final setup = CustomerTestSetup(server.backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);
  });

  // 좁은 폰과 큰 글자에서 넘치지 않는지(그림은 tool/shoot_text_scales.sh — test/support/scale_shots.dart).
  layoutShots(
    'value-complete-sheet',
    ScreenKeys.visitDetail,
    height: 844,
    target: () => find.ancestor(of: find.text(AppStrings.completeTitle), matching: find.byType(AppCard)).first,
    (tester) async {
      final server = _Server(status: 'in_progress');
      final setup = CustomerTestSetup(server.backend.call, overrides: _today);
      addTearDown(setup.container.dispose);
      await _open(tester, setup);
      await _tap(tester, _button(AppStrings.actionComplete));
      await _tap(tester, _button(AppStrings.completeWithoutRecord));
    },
  );
}
