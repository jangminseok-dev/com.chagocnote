import 'dart:async';

import 'package:chagocnote/core/proxy/media_images.dart';
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/core/time/grooming_cycle.dart';
import 'package:chagocnote/core/storage/prefs_store.dart';
import 'package:chagocnote/core/time/today_provider.dart';
import 'package:chagocnote/design/widgets/app_button.dart';
import 'package:chagocnote/design/widgets/app_card.dart';
import 'package:chagocnote/design/widgets/app_photo_tile.dart';
import 'package:chagocnote/design/widgets/app_words_line.dart';
import 'package:chagocnote/design/widgets/pressable.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/customer_test_app.dart';
import '../../../support/fake_http_client_adapter.dart';
import '../../../support/upload_fakes.dart';
import '../../../support/visit_fixtures.dart';
import '../../../support/visit_test_backend.dart';
import '../../../support/scale_shots.dart';

final _today = [todayProvider.overrideWithValue(DateTime(2026, 9, 23))];

const _date = '2026-09-23';

Map<String, dynamic> _v(
  int id,
  String start, {
  int duration = 60,
  String status = 'reserved',
  String pet = '콩이',
  int petId = 11,
  String owner = '김민지',
  int customerId = 7,
  List<Map<String, dynamic>>? menus,
}) => visitJson(
  visitId: id,
  date: _date,
  start: start,
  durationMinutes: duration,
  status: status,
  pet: visitPetJson(petId: petId, name: pet),
  customer: visitCustomerJson(customerId: customerId, name: owner),
  menus: menus,
);

/// 목업의 하루 — 콩이 완료([sent]면 알림장 보냄), 두부·보리 미용 중(묶음),
/// 1시간 빈 뒤 몽이 예약, 겹치는 코코 예약.
List<Map<String, dynamic>> _mockupItems({
  String duoStatus = 'in_progress',
  bool sent = false,
}) => [
  dayItemJson(
    _v(
      1,
      '10:00',
      duration: 150,
      status: 'completed',
      menus: [menuBriefJson(menuId: 4, name: '전체 미용')],
    ),
    reportSent: sent,
  ),
  dayItemJson(
    _v(
      2,
      '13:00',
      duration: 90,
      status: duoStatus,
      pet: '두부',
      owner: '이수진',
      customerId: 8,
    ),
    groupKey: 'duo',
  ),
  dayItemJson(
    _v(
      3,
      '13:00',
      duration: 90,
      status: duoStatus,
      pet: '보리',
      petId: 12,
      owner: '이수진',
      customerId: 8,
    ),
    groupKey: 'duo',
  ),
  dayItemJson(
    _v(
      4,
      '15:30',
      duration: 120,
      pet: '몽이',
      owner: '박하늘',
      customerId: 9,
      menus: [menuBriefJson(menuId: 2, name: '위생')],
    ),
    overlapping: true,
  ),
  dayItemJson(
    _v(5, '17:00', pet: '코코', owner: '최유리', customerId: 10, menus: []),
    overlapping: true,
  ),
];

VisitTestBackend _backend([List<Map<String, dynamic>>? items]) =>
    VisitTestBackend({
      'GET /v1/shops/3/visits': (o, b) => FakeResponse(
        statusCode: 200,
        data: dayJson(date: _date, items: items ?? _mockupItems()),
      ),
      'POST /v1/shops/3/visits/transitions': (o, b) => FakeResponse(
        statusCode: 200,
        data: {
          'visits': [_v(2, '13:00', status: 'completed')],
        },
      ),
      'GET /v1/shops/3/visits/2': (o, b) => FakeResponse(
        statusCode: 200,
        data: visitDetailJson(visit: _v(2, '13:00', pet: '두부')),
      ),
      'GET /v1/shops/3/visits/2/next-draft': (o, b) => FakeResponse(
        statusCode: 200,
        data: nextDraftJson(
          petIds: [11, 12],
          startsAt: '2026-10-21T13:00:00+09:00',
        ),
      ),
      'POST /v1/shops/3/closed-dates': (o, b) =>
          FakeResponse(statusCode: 200, data: {'date': _date, 'note': null}),
      'DELETE /v1/shops/3/closed-dates/$_date': (o, b) =>
          const FakeResponse(statusCode: 204),
    });

Future<void> _open(WidgetTester tester, CustomerTestSetup setup) async {
  useTallView(tester, height: 1100);
  await pushOnHome<Object?>(tester, setup, '/visits/day/$_date');
}

Finder _button(String label) =>
    find.byWidgetPredicate((w) => w is AppButton && w.label == label);

/// [name] 이 든 목록 카드(또는 시간표 블록)의 글을 놓인 차례대로.
List<String> _textsOf(String name, {Type within = AppCard}) => [
  for (final e in find
      .descendant(
        of: find.ancestor(of: find.text(name), matching: find.byType(within)).first,
        matching: find.byType(Text),
      )
      .evaluate())
    (e.widget as Text).data ?? (e.widget as Text).textSpan!.toPlainText(),
];

void main() {
  testWidgets('묶음을 카드 하나로, 상태에 맞는 버튼과 빈 시간·겹침 표시를 보인다', (tester) async {
    final setup = CustomerTestSetup(_backend().call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    expect(find.byKey(ScreenKeys.day), findsOneWidget);
    expect(
      setup.adapter.requests
          .firstWhere((r) => r.path == '/v1/shops/3/visits')
          .queryParameters,
      {'date': _date},
    );
    expect(tester.widget<AppWordsLine>(find.byType(AppWordsLine)).words, ['5마리', '완료 1', '미용 중 2', '예약 2']);
    expect(find.text('두부, 보리'), findsOneWidget);
    expect(find.text('~14:30'), findsOneWidget);
    // 보호자는 이름 옆, 메뉴는 아랫줄, 살펴볼 것은 그 아래, 상태는 오른쪽이다.
    expect(_textsOf('두부, 보리'), ['13:00', '~14:30', '두부, 보리', '이수진', '목욕', AppStrings.actionCompleteShort]);
    expect(find.text(AppStrings.gapText(60)), findsOneWidget);
    expect(_textsOf('몽이').sublist(2, 6), ['몽이', '박하늘', '위생', AppStrings.markOverlap]);
    expect(_textsOf('코코').sublist(2, 6), ['코코', '최유리', AppStrings.noMenu, AppStrings.markOverlap]);
    expect(_button(AppStrings.actionCompleteShort), findsOneWidget);
    expect(_button(AppStrings.actionStart), findsNWidgets(2));
    expect(find.text(AppStrings.statusCompleted), findsOneWidget);
  });

  testWidgets('상태가 섞인 가족 카드는 아이별 상태를 적고, 아직 진행 가능한 아이만 버튼으로 보낸다', (
    tester,
  ) async {
    final backend = _backend([
      dayItemJson(
        _v(
          2,
          '13:00',
          status: 'completed',
          pet: '두부',
          owner: '이수진',
          customerId: 8,
        ),
        groupKey: 'duo',
      ),
      dayItemJson(
        _v(
          3,
          '13:00',
          status: 'in_progress',
          pet: '보리',
          petId: 12,
          owner: '이수진',
          customerId: 8,
        ),
        groupKey: 'duo',
      ),
      dayItemJson(
        _v(
          4,
          '15:00',
          status: 'canceled',
          pet: '몽이',
          owner: '박하늘',
          customerId: 9,
        ),
        groupKey: 'trio',
      ),
      dayItemJson(
        _v(
          5,
          '15:00',
          status: 'completed',
          pet: '코코',
          petId: 13,
          owner: '박하늘',
          customerId: 9,
        ),
        groupKey: 'trio',
      ),
    ]);
    Map<String, dynamic>? sent;
    backend.routes['POST /v1/shops/3/visits/transitions'] = (o, body) {
      sent = bodyOf(body);
      return FakeResponse(
        statusCode: 200,
        data: {
          'visits': [_v(3, '13:00', status: 'completed', pet: '보리', petId: 12)],
        },
      );
    };
    backend.routes['GET /v1/shops/3/visits/3/next-draft'] = (o, b) =>
        FakeResponse(statusCode: 200, data: nextDraftJson(petIds: [12]));
    // 기록 화면은 보리(3)의 상세를 읽는다 — 묶음의 두부(2)는 이미 완료라 함께 보내지 않는다.
    backend.routes['GET /v1/shops/3/visits/3'] = (o, b) => FakeResponse(
      statusCode: 200,
      data: visitDetailJson(
        visit: _v(3, '13:00', status: 'in_progress', pet: '보리', petId: 12),
        group: [_v(2, '13:00', status: 'completed', pet: '두부')],
      ),
    );
    final setup = CustomerTestSetup(backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    expect(find.text('두부 완료, 보리 미용 중'), findsOneWidget);
    // 진행 가능한 아이가 없는 묶음(취소·완료)은 칩만.
    expect(find.text('몽이 취소, 코코 완료'), findsOneWidget);
    expect(_button(AppStrings.actionCompleteShort), findsOneWidget);
    expect(_button(AppStrings.actionStart), findsNothing);

    await tester.tap(_button(AppStrings.actionCompleteShort));
    await settle(tester);
    // 기록 화면에 교육 줄이 생겨 버튼이 아래로 밀렸다 — 기록 화면의 목록을 굴린다.
    await tester.scrollUntilVisible(
      _button(AppStrings.completeWithoutRecord),
      300,
      scrollable: find.descendant(
        of: find.byKey(ScreenKeys.visitRecord),
        matching: find.byType(Scrollable),
      ).first,
    );
    await tester.tap(_button(AppStrings.completeWithoutRecord));
    await settle(tester);
    expect(sent, {
      'visit_ids': [3],
      'action': 'complete',
    });
    expect(setup.calls, contains('GET /v1/shops/3/visits/3/next-draft'));
  });

  testWidgets('카드의 [시작]은 묶음 전체를 한 번에 보내고 그날 목록을 다시 불러온다', (tester) async {
    final backend = _backend(_mockupItems(duoStatus: 'reserved'));
    Map<String, dynamic>? sent;
    backend.routes['POST /v1/shops/3/visits/transitions'] = (o, body) {
      sent = bodyOf(body);
      return FakeResponse(
        statusCode: 200,
        data: {
          'visits': [_v(2, '13:00', status: 'in_progress')],
        },
      );
    };
    final setup = CustomerTestSetup(backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);
    setup.adapter.requests.clear();

    await tester.tap(_button(AppStrings.actionStart).first);
    await settle(tester);

    expect(sent, {
      'visit_ids': [2, 3],
      'action': 'start',
    });
    expect(setup.calls, contains('GET /v1/shops/3/visits'));
  });

  testWidgets(
    '카드의 [완료하기]는 묶음 첫 아이의 기록 화면을 열고, 완료하면 묶음을 함께 완료한 뒤 다음 예약 시트를 띄운다',
    (tester) async {
      final backend = _backend();
      Map<String, dynamic>? sent;
      backend.routes['GET /v1/shops/3/visits/2'] = (o, b) => FakeResponse(
        statusCode: 200,
        data: visitDetailJson(
          visit: _v(2, '13:00', status: 'in_progress', pet: '두부'),
          group: [_v(3, '13:00', status: 'in_progress', pet: '보리', petId: 12)],
        ),
      );
      backend.routes['POST /v1/shops/3/visits/transitions'] = (o, body) {
        sent = bodyOf(body);
        return FakeResponse(
          statusCode: 200,
          data: {
            'visits': [_v(2, '13:00', status: 'completed')],
          },
        );
      };
      final setup = CustomerTestSetup(backend.call, overrides: _today);
      addTearDown(setup.container.dispose);
      await _open(tester, setup);

      await tester.tap(_button(AppStrings.actionCompleteShort));
      await settle(tester);
      expect(find.byKey(ScreenKeys.visitRecord), findsOneWidget);
      // 기록 화면에 교육 줄이 생겨 버튼이 아래로 밀렸다 — 기록 화면의 목록을 굴린다.
      await tester.scrollUntilVisible(
        _button(AppStrings.completeWithoutRecord),
        300,
        scrollable: find.descendant(
          of: find.byKey(ScreenKeys.visitRecord),
          matching: find.byType(Scrollable),
        ).first,
      );
      await tester.tap(_button(AppStrings.completeWithoutRecord));
      await settle(tester);

      expect(sent, {
        'visit_ids': [2, 3],
        'action': 'complete',
      });
      expect(find.text(AppStrings.completeTitle), findsOneWidget);
      expect(
        find.textContaining(AppStrings.nextDraftLine(4, '10월 21일 수 13:00', draftSourceLabel(CycleSource.none))),
        findsOneWidget,
      );
      await tester.tap(_button(AppStrings.close));
      await settle(tester);
      expect(find.byKey(ScreenKeys.day), findsOneWidget);
    },
  );

  testWidgets('한 카드를 보내는 동안 다른 카드의 버튼도 막는다', (tester) async {
    final backend = _backend(_mockupItems(duoStatus: 'reserved'));
    final gate = Completer<FakeResponse>();
    backend.routes['POST /v1/shops/3/visits/transitions'] = (o, b) =>
        gate.future;
    final setup = CustomerTestSetup(backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await tester.tap(_button(AppStrings.actionStart).first);
    await tester.pump();

    final buttons = tester.widgetList<AppButton>(
      _button(AppStrings.actionStart),
    );
    expect(buttons.every((b) => b.onPressed == null), isTrue);
    gate.complete(
      FakeResponse(
        statusCode: 200,
        data: {
          'visits': [_v(2, '13:00', status: 'in_progress')],
        },
      ),
    );
    await settle(tester);
  });

  testWidgets('서버가 거절하면 문구를 보인다', (tester) async {
    final backend = _backend(_mockupItems(duoStatus: 'reserved'));
    backend.routes['POST /v1/shops/3/visits/transitions'] = (o, b) =>
        const FakeResponse(
          statusCode: 409,
          data: {'code': 'VISIT_STATE_CONFLICT', 'message': 'x'},
        );
    final setup = CustomerTestSetup(backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await tester.tap(_button(AppStrings.actionStart).first);
    await settle(tester);

    expect(find.textContaining('다른 기기에서 먼저'), findsOneWidget);
  });

  testWidgets('카드의 사진 자리는 대표 사진이다 — 가족은 두 장을 겹치고, 사진 없는 아이는 회색', (
    tester,
  ) async {
    final images = FakeMediaImages();
    final setup = CustomerTestSetup(
      _backend([
        dayItemJson(
          _v(1, '10:00', status: 'completed'),
          groupKey: 'g1',
          hasRecord: true,
          cover: thumbUrl(51),
        ),
        dayItemJson(
          _v(2, '10:00', status: 'completed', pet: '보리', petId: 12),
          groupKey: 'g1',
        ),
      ]).call,
      overrides: [..._today, mediaImagesProvider.overrideWithValue(images)],
    );
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    final tiles = tester
        .widgetList<AppPhotoTile>(find.byType(AppPhotoTile))
        .toList();
    expect(tiles, hasLength(2));
    expect(tiles.first.image, same(images.image));
    expect(tiles.last.image, isNull);
    expect(images.urls.toSet(), {thumbUrl(51)});
  });

  testWidgets('카드를 누르면 묶음의 첫 방문 상세로 간다', (tester) async {
    final setup = CustomerTestSetup(_backend().call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await tester.tap(find.text('두부, 보리'));
    await settle(tester);

    expect(find.byKey(ScreenKeys.visitDetail), findsOneWidget);
  });

  testWidgets('정리 안 된 예약과 취소는 표시하고, 취소는 빈 시간으로 센다', (tester) async {
    final setup = CustomerTestSetup(
      _backend([
        dayItemJson(_v(1, '10:00'), unresolved: true),
        dayItemJson(
          _v(2, '11:00', status: 'canceled', pet: '두부', customerId: 8),
        ),
        dayItemJson(_v(3, '12:00', pet: '몽이', customerId: 9)),
      ]).call,
      overrides: _today,
    );
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    expect(_textsOf('콩이').sublist(2, 6), ['콩이', '김민지', '목욕', AppStrings.markUnresolved]);
    expect(find.text(AppStrings.statusCanceled), findsOneWidget);
    expect(find.text(AppStrings.gapText(60)), findsOneWidget);
    expect(tester.widget<AppWordsLine>(find.byType(AppWordsLine)).words, ['2마리', '예약 2', '취소 1']);
  });

  /// 완료한 셋 — 콩이는 보냄, 두부·보리(가족)는 두부만 보냄, 몽이는 안 보냄.
  List<Map<String, dynamic>> sentItems() => [
    dayItemJson(_v(1, '10:00', status: 'completed'), reportSent: true),
    dayItemJson(
      _v(
        2,
        '12:00',
        status: 'completed',
        pet: '두부',
        owner: '이수진',
        customerId: 8,
      ),
      groupKey: 'duo',
      reportSent: true,
    ),
    dayItemJson(
      _v(
        3,
        '12:00',
        status: 'completed',
        pet: '보리',
        petId: 12,
        owner: '이수진',
        customerId: 8,
      ),
      groupKey: 'duo',
    ),
    dayItemJson(
      _v(
        4,
        '14:00',
        status: 'completed',
        pet: '몽이',
        owner: '박하늘',
        customerId: 9,
      ),
    ),
  ];

  testWidgets('알림장을 보낸 방문의 카드에 "알림장 보냄"이 보이고, 안 보낸 방문에는 없다', (tester) async {
    final setup = CustomerTestSetup(
      _backend(sentItems()).call,
      overrides: _today,
    );
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    expect(_textsOf('콩이').last, AppStrings.reportSentMark);
    // 가족은 한 아이만 보냈으면 적지 않는다.
    expect(_textsOf('두부, 보리'), isNot(contains(AppStrings.reportSentMark)));
    expect(_textsOf('몽이'), isNot(contains(AppStrings.reportSentMark)));
  });

  testWidgets('결제한 방문의 카드와 시간표 블록에 "결제 완료"가 "알림장 보냄" 앞에 붙는다(⑬)', (tester) async {
    final items = [
      dayItemJson(
        _v(1, '10:00', status: 'completed'),
        reportSent: true,
        marks: ['report_sent', 'paid'],
      ),
      dayItemJson(_v(4, '14:00', status: 'completed', pet: '몽이', owner: '박하늘', customerId: 9)),
    ];
    final setup = CustomerTestSetup(_backend(items).call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    expect(_textsOf('콩이').sublist(5), [AppStrings.statusCompleted, AppStrings.paidMark, AppStrings.reportSentMark]);
    expect(_textsOf('몽이').sublist(5), [AppStrings.statusCompleted]);
  });

  testWidgets('시간표 블록에도 "결제 완료"를 적는다(⑬)', (tester) async {
    final items = [
      dayItemJson(
        _v(1, '10:00', status: 'completed'),
        reportSent: true,
        marks: ['report_sent', 'paid'],
      ),
    ];
    final setup = CustomerTestSetup(_backend(items).call, overrides: _today);
    addTearDown(setup.container.dispose);
    await setup.prefs.write(PrefsKeys.dayViewMode, 'timeline');
    await _open(tester, setup);
    expect(
      _textsOf('콩이, 김민지', within: Pressable),
      ['콩이, 김민지', '목욕', AppStrings.statusCompleted, '${AppStrings.paidMark}, ${AppStrings.reportSentMark}'],
    );
  });

  testWidgets('머리에 남은 일의 수(⑬) — 0 인 것은 없고, 누르면 그 종류부터 하루 마무리가 열린다', (tester) async {
    final backend = _backend();
    backend.routes['GET /v1/shops/3/visits'] = (o, b) => FakeResponse(
      statusCode: 200,
      data: dayJson(date: _date, items: _mockupItems(), unpaid: 2, reportUnsent: 1),
    );
    backend.routes['GET /v1/shops/3/days/$_date/wrap-up'] = (o, b) => FakeResponse(
      statusCode: 200,
      data: wrapUpJson(
        date: _date,
        cards: [
          wrapUpCardJson(kind: 'unpaid', visit: _v(1, '10:00', status: 'completed')),
          wrapUpCardJson(kind: 'report_unsent', visit: _v(1, '10:00', status: 'completed')),
        ],
      ),
    );
    final setup = CustomerTestSetup(backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    expect(find.text(AppStrings.remainingUnpaid(2)), findsOneWidget);
    expect(find.text(AppStrings.remainingReportUnsent(1)), findsOneWidget);
    expect(find.textContaining(AppStrings.markUnresolved), findsNothing);

    await tester.tap(find.text(AppStrings.remainingReportUnsent(1)));
    await settle(tester);
    expect(find.byKey(ScreenKeys.wrapUp), findsOneWidget);
    expect(find.text(AppStrings.wrapUpKindReport), findsOneWidget);
  });

  testWidgets('시간표의 블록에도 "알림장 보냄"을 적는다', (tester) async {
    final setup = CustomerTestSetup(
      _backend(sentItems()).call,
      overrides: _today,
    );
    addTearDown(setup.container.dispose);
    await setup.prefs.write(PrefsKeys.dayViewMode, 'timeline');
    await _open(tester, setup);

    expect(_textsOf('콩이, 김민지', within: Pressable).sublist(1), ['목욕', AppStrings.statusCompleted, AppStrings.reportSentMark]);
    expect(_textsOf('두부, 보리, 이수진', within: Pressable).sublist(1), ['목욕', AppStrings.statusCompleted]);
    expect(_textsOf('몽이, 박하늘', within: Pressable).sublist(1), ['목욕', AppStrings.statusCompleted]);
  });

  testWidgets('시간표로 바꾸면 기기에 기억하고 시간 줄 위에 묶음을 그린다(취소는 그리지 않는다)', (tester) async {
    final setup = CustomerTestSetup(
      _backend([
        ..._mockupItems(),
        dayItemJson(
          _v(6, '11:00', status: 'canceled', pet: '별이', customerId: 11),
        ),
      ]).call,
      overrides: _today,
    );
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await tester.tap(find.bySemanticsLabel(AppStrings.viewAsTimeline));
    await settle(tester);

    expect(await setup.prefs.read(PrefsKeys.dayViewMode), 'timeline');
    expect(find.text('10:00'), findsOneWidget);
    expect(find.text('19:00'), findsOneWidget);
    expect(find.text('Wednesday'), findsOneWidget);
    expect(find.text('두부, 보리, 이수진'), findsOneWidget);
    expect(find.textContaining('별이'), findsNothing);
    expect(_button(AppStrings.actionStart), findsNothing);
    // 겹치는 몽이·코코는 옆 칸이다.
    final mong = tester.getRect(find.text('몽이, 박하늘'));
    final coco = tester.getRect(find.text('코코, 최유리'));
    expect(coco.left, greaterThan(mong.left));
  });

  testWidgets('기억한 것이 시간표면 시간표로 연다', (tester) async {
    final setup = CustomerTestSetup(_backend().call, overrides: _today);
    addTearDown(setup.container.dispose);
    await setup.prefs.write(PrefsKeys.dayViewMode, 'timeline');
    await _open(tester, setup);

    expect(find.text('10:00'), findsOneWidget);
    expect(_button(AppStrings.actionStart), findsNothing);
  });

  testWidgets('30분 방문도 시간표에서 넘치지 않는다', (tester) async {
    final setup = CustomerTestSetup(
      _backend([dayItemJson(_v(1, '10:00', duration: 30))]).call,
      overrides: _today,
    );
    addTearDown(setup.container.dispose);
    await setup.prefs.write(PrefsKeys.dayViewMode, 'timeline');
    await _open(tester, setup);

    expect(tester.takeException(), isNull);
    // 이름만으로는 아쉽다 — 메뉴를 이름 옆에 놓는다(A2 잔여).
    expect(find.text('콩이, 목욕'), findsOneWidget);
    expect(find.text('콩이'), findsNothing);
  });

  testWidgets('마감이 19:30 이면 시간표가 20:00 까지 그린다', (tester) async {
    final backend = _backend([dayItemJson(_v(1, '10:00', duration: 60))]);
    backend.routes['GET /v1/shops/3/visit-settings'] = (o, b) =>
        FakeResponse(statusCode: 200, data: settingsJson(closesAt: '19:30:00'));
    final setup = CustomerTestSetup(backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await setup.prefs.write(PrefsKeys.dayViewMode, 'timeline');
    await _open(tester, setup);

    expect(find.text('19:00'), findsOneWidget);
    expect(find.text('20:00'), findsOneWidget);
  });

  testWidgets('사장은 ··· 로 이 날을 휴무로 표시하고 해제한다', (tester) async {
    var closed = false;
    final backend = _backend([]);
    backend.routes['GET /v1/shops/3/visits'] = (o, b) => FakeResponse(
      statusCode: 200,
      data: dayJson(date: _date, closedDay: closed),
    );
    backend.routes['POST /v1/shops/3/closed-dates'] = (o, b) {
      closed = true;
      return FakeResponse(statusCode: 200, data: {'date': _date, 'note': null});
    };
    backend.routes['DELETE /v1/shops/3/closed-dates/$_date'] = (o, b) {
      closed = false;
      return const FakeResponse(statusCode: 204);
    };
    final setup = CustomerTestSetup(backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await tester.tap(find.bySemanticsLabel(AppStrings.more));
    await settle(tester);
    await tester.tap(find.text(AppStrings.markClosedDate));
    await settle(tester);
    expect(setup.calls, contains('POST /v1/shops/3/closed-dates'));
    expect(find.text(AppStrings.closedDayNote), findsOneWidget);
    expect(find.text('0마리'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel(AppStrings.more));
    await settle(tester);
    await tester.tap(find.text(AppStrings.unmarkClosedDate));
    await settle(tester);
    expect(setup.calls, contains('DELETE /v1/shops/3/closed-dates/$_date'));
    expect(find.text('0마리'), findsOneWidget);
  });

  testWidgets('직원에게는 ··· 가 없다(V8)', (tester) async {
    final setup = CustomerTestSetup(
      _backend().call,
      role: 'staff',
      overrides: _today,
    );
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    expect(find.bySemanticsLabel(AppStrings.more), findsNothing);
  });

  testWidgets('예약이 없으면 안내하고, 휴무일은 머리에 적는다', (tester) async {
    final backend = _backend();
    backend.routes['GET /v1/shops/3/visits'] = (o, b) => FakeResponse(
      statusCode: 200,
      data: dayJson(date: _date, closedDay: true),
    );
    final setup = CustomerTestSetup(backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    expect(find.text(AppStrings.dayEmpty), findsOneWidget);
    expect(find.text(AppStrings.closedDayNote), findsOneWidget);
    expect(find.text('0마리'), findsOneWidget);
  });

  testWidgets('+ 는 그 날짜로 예약 등록을 연다', (tester) async {
    final setup = CustomerTestSetup(_backend().call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);

    await tester.tap(find.bySemanticsLabel(AppStrings.addReservation));
    await settle(tester);
    await tester.tap(find.text('이수진 · 010-12··-5678'));
    await settle(tester);

    expect(find.byKey(ScreenKeys.registerVisit), findsOneWidget);
    final slotDates = {
      for (final r in setup.adapter.requests)
        if (r.path.endsWith('/slots')) r.queryParameters['date'],
    };
    expect(slotDates, {_date});
  });

  testWidgets('불러오지 못하면 다시 시도한다', (tester) async {
    var fail = true;
    final backend = _backend();
    final ok = backend.routes['GET /v1/shops/3/visits']!;
    backend.routes['GET /v1/shops/3/visits'] = (o, b) =>
        fail ? const FakeResponse(statusCode: 503, data: 'x') : ok(o, b);
    final setup = CustomerTestSetup(backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);
    expect(_button(AppStrings.retry), findsOneWidget);

    fail = false;
    await tester.tap(_button(AppStrings.retry));
    await settle(tester);

    expect(find.text('두부, 보리'), findsOneWidget);
  });

  testWidgets('당겨서 새로고침하면 다시 읽고, 실패하면 목록은 두고 위에 띠를 보인다 — 띠의 [다시 시도]로 다시 읽는다', (
    tester,
  ) async {
    var fail = false;
    var calls = 0;
    final backend = _backend();
    final ok = backend.routes['GET /v1/shops/3/visits']!;
    backend.routes['GET /v1/shops/3/visits'] = (o, b) {
      calls++;
      return fail ? const FakeResponse(statusCode: 503, data: 'x') : ok(o, b);
    };
    final setup = CustomerTestSetup(backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);
    expect(calls, 1);

    fail = true;
    await tester.fling(find.text('두부, 보리'), const Offset(0, 400), 1000);
    await settle(tester);
    expect(calls, 2);
    expect(find.text('두부, 보리'), findsOneWidget, reason: '받은 목록은 그대로');
    expect(find.text('잠시 문제가 생겼어요. 조금 뒤에 다시 해 주세요.'), findsOneWidget);

    fail = false;
    await tester.tap(find.text(AppStrings.retry));
    await settle(tester);
    expect(calls, 3);
    expect(find.text('잠시 문제가 생겼어요. 조금 뒤에 다시 해 주세요.'), findsNothing);
  });

  testWidgets('하루 목록 골든', (tester) async {
    final setup = CustomerTestSetup(
      _backend(_mockupItems(sent: true)).call,
      overrides: _today,
    );
    addTearDown(setup.container.dispose);
    await _open(tester, setup);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();

    await expectLater(
      find.byKey(ScreenKeys.day),
      matchesGoldenFile('goldens/day_list.png'),
    );
  });

  testWidgets('하루 목록 골든 — 머리의 남은 일과 줄의 결제 완료(⑬)', (tester) async {
    final items = _mockupItems(sent: true);
    items.first['marks'] = ['paid', 'report_sent'];
    final backend = _backend(items);
    backend.routes['GET /v1/shops/3/visits'] = (o, b) => FakeResponse(
      statusCode: 200,
      data: dayJson(date: _date, items: items, unpaid: 1, reportUnsent: 2),
    );
    final setup = CustomerTestSetup(backend.call, overrides: _today);
    addTearDown(setup.container.dispose);
    await _open(tester, setup);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();

    await expectLater(
      find.byKey(ScreenKeys.day),
      matchesGoldenFile('goldens/day_list_remaining.png'),
    );
  });

  testWidgets('하루 시간표 골든', (tester) async {
    final setup = CustomerTestSetup(_backend().call, overrides: _today);
    addTearDown(setup.container.dispose);
    await setup.prefs.write(PrefsKeys.dayViewMode, 'timeline');
    await _open(tester, setup);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();

    await expectLater(
      find.byKey(ScreenKeys.day),
      matchesGoldenFile('goldens/day_timeline.png'),
    );
  });

  // 큰 글자 그림(tool/shoot_text_scales.sh) — 보통의 flutter test 에서는 등록되지 않는다.
  scaleShots('1-day', ScreenKeys.day, (tester) async {
    final setup = CustomerTestSetup(
      _backend(_mockupItems(sent: true)).call,
      overrides: _today,
    );
    addTearDown(setup.container.dispose);
    await _open(tester, setup);
  });
}
