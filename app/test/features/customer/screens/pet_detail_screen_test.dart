import 'dart:async';

import 'package:chagocnote/core/plugs/pet_records_plug.dart';
import 'package:chagocnote/core/proxy/media_images.dart';
import 'package:chagocnote/core/router/app_router.dart';
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/features/customer/screens/grooming_consent_row.dart';
import 'package:chagocnote/features/customer/screens/pet_detail_screen.dart';
import 'package:chagocnote/design/widgets/app_segment.dart';
import 'package:chagocnote/design/widgets/app_back_button.dart';
import 'package:chagocnote/design/widgets/app_button.dart';
import 'package:chagocnote/design/widgets/app_photo_tile.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/customer_fixtures.dart';
import '../../../support/customer_test_app.dart';
import '../../../support/fake_http_client_adapter.dart';
import '../../../support/upload_fakes.dart';
import '../../../support/visit_fixtures.dart';
import '../../../support/scale_shots.dart';

/// 홈에서 반려동물 상세를 쌓아 연다(뒤로 가면 홈).
Future<void> _openPet(
  WidgetTester tester,
  CustomerTestSetup setup,
  int petId,
) async {
  await tester.pumpWidget(customerRouterApp(setup.container));
  await tester.pumpAndSettle();
  setup.container.read(routerProvider).push('/pets/$petId');
  await tester.pumpAndSettle();
}

Finder _button(String label) =>
    find.byWidgetPredicate((w) => w is AppButton && w.label == label);

Future<void> _chooseAction(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(AppStrings.more));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

/// 보호자 탭은 보호자 계정 연결도 읽는다(⑦-3). 이 파일의 테스트는 이어지지 않은 고객으로 둔다.
bool _isGuardianLink(RequestOptions options) =>
    options.method == 'GET' &&
    options.path == '/v1/shops/3/customers/7/guardian-link';

final _notLinked = FakeResponse(
  statusCode: 200,
  data: guardianLinkJson(linked: false),
);

void main() {
  testWidgets('이름·질병 수·요약과 탭 넷을 보이고, 보호자 탭은 전체 번호를 고객 상세에서 받는다', (
    tester,
  ) async {
    final setup = CustomerTestSetup((options, body) {
      switch ('${options.method} ${options.path}') {
        case 'GET /v1/shops/3/pets/11':
          return FakeResponse(statusCode: 200, data: petDetailJson());
        case 'GET /v1/shops/3/customers/7':
          return FakeResponse(statusCode: 200, data: customerDetailJson());
      }
      if (_isGuardianLink(options)) return _notLinked;
      fail('예상하지 못한 요청: ${options.method} ${options.path}');
    });
    addTearDown(setup.container.dispose);

    await _openPet(tester, setup, 11);

    expect(find.byKey(ScreenKeys.petDetail), findsOneWidget);
    expect(find.text('콩이'), findsOneWidget);
    expect(find.text(AppStrings.conditionCount(1)), findsOneWidget);
    expect(find.text('강아지, 말티즈, 여아(중성화), 5살, 3.2kg'), findsOneWidget);
    expect(find.text('2021.03.04'), findsOneWidget);
    expect(find.text('귀 만지면 싫어함'), findsOneWidget);
    expect(setup.calls, isNot(contains('GET /v1/shops/3/customers/7')));

    await tester.tap(find.text(AppStrings.petTabConditions));
    await tester.pumpAndSettle();
    expect(find.text('슬개골 탈구'), findsOneWidget);
    expect(find.text('2기'), findsOneWidget);

    await tester.tap(find.text(AppStrings.petTabOwner));
    await tester.pumpAndSettle();
    expect(find.text('010-1234-5678'), findsOneWidget);
    // 동의 여부는 왼쪽, 바뀐 날은 같은 줄의 오른쪽 끝이다.
    expect(
      tester.getRect(find.text('2026.09.20')).left,
      greaterThan(tester.getRect(find.text(AppStrings.marketingAgreed)).right),
    );
    expect(find.text('오후 방문 선호'), findsOneWidget);
  });

  testWidgets('보호자 탭은 노쇼 횟수와 다가오는 예약을 보이고, 예약을 누르면 방문 상세로 간다', (tester) async {
    final setup = CustomerTestSetup((options, body) {
      switch ('${options.method} ${options.path}') {
        case 'GET /v1/shops/3/pets/11':
          return FakeResponse(statusCode: 200, data: petDetailJson());
        case 'GET /v1/shops/3/customers/7':
          return FakeResponse(
            statusCode: 200,
            data: customerDetailJson(
              noShowCount: 2,
              upcomingVisits: [
                upcomingVisitJson(),
                upcomingVisitJson(
                  visitId: 102,
                  petId: null,
                  petName: null,
                  startsAt: '2026-10-05T11:00:00+09:00',
                ),
              ],
            ),
          );
        case 'GET /v1/shops/3/visits/101':
          return FakeResponse(statusCode: 200, data: visitDetailJson());
      }
      // 홈(캘린더 탭)의 요청은 그냥 실패시킨다.
      return const FakeResponse(statusCode: 500, data: 'x');
    });
    addTearDown(setup.container.dispose);
    // 보호자 탭은 길다 — 다가오는 예약 카드까지 한 화면에 그려지게 한다.
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _openPet(tester, setup, 11);

    await tester.tap(find.text(AppStrings.petTabOwner));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.noShowCountLabel), findsOneWidget);
    expect(find.text(AppStrings.timesCount(2)), findsOneWidget);
    expect(find.text('노쇼 2번'), findsNothing);
    expect(find.text('10월 2일 금 14:00'), findsOneWidget);
    expect(find.text('10월 5일 월 11:00'), findsOneWidget);
    expect(find.text(AppStrings.ownerOnly), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('10월 2일 금'));
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();

    expect(find.byKey(ScreenKeys.visitDetail), findsOneWidget);
  });

  testWidgets('다가오는 예약이 없으면 "없음"이다', (tester) async {
    final setup = CustomerTestSetup((options, body) {
      switch ('${options.method} ${options.path}') {
        case 'GET /v1/shops/3/pets/11':
          return FakeResponse(statusCode: 200, data: petDetailJson());
        case 'GET /v1/shops/3/customers/7':
          return FakeResponse(statusCode: 200, data: customerDetailJson());
      }
      return const FakeResponse(statusCode: 500, data: 'x');
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);

    await tester.tap(find.text(AppStrings.petTabOwner));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.timesCount(0)), findsOneWidget);
    expect(find.text(AppStrings.noUpcomingVisits), findsOneWidget);
  });

  testWidgets('질병 없음을 확인한 아이는 질병 탭에 그렇게 보인다', (tester) async {
    final setup = CustomerTestSetup((options, body) {
      return FakeResponse(
        statusCode: 200,
        data: petDetailJson(
          pet: petJson(noKnownConditions: true, birthDate: null),
        ),
      );
    });
    addTearDown(setup.container.dispose);

    await _openPet(tester, setup, 11);
    expect(find.text(AppStrings.conditionCount(0)), findsNothing);
    expect(find.text(AppStrings.ageUnknown), findsOneWidget);

    await tester.tap(find.text(AppStrings.petTabConditions));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.noKnownConditionsConfirmed), findsOneWidget);
  });

  testWidgets('쉬는 아이로 두기는 확인을 거쳐 표시하고, 다시 불러온 상세에 표시가 보인다', (tester) async {
    var passed = false;
    final setup = CustomerTestSetup((options, body) {
      switch ('${options.method} ${options.path}') {
        case 'GET /v1/shops/3/pets/11':
          return FakeResponse(
            statusCode: 200,
            data: petDetailJson(
              pet: petJson(
                passedAwayAt: passed ? '2026-09-22T01:00:00Z' : null,
              ),
            ),
          );
        case 'POST /v1/shops/3/pets/11/passed-away':
          passed = true;
          return FakeResponse(statusCode: 200, data: petDetailJson());
      }
      if (_isGuardianLink(options)) return _notLinked;
      fail('예상하지 못한 요청: ${options.method} ${options.path}');
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);

    await _chooseAction(tester, AppStrings.markResting);
    expect(find.text(AppStrings.markRestingConfirm), findsOneWidget);
    await tester.tap(_button(AppStrings.markResting));
    await tester.pumpAndSettle();

    expect(setup.calls, contains('POST /v1/shops/3/pets/11/passed-away'));
    expect(find.text(AppStrings.restingBadge), findsOneWidget);
  });

  testWidgets('쉬는 아이에서 되돌리기는 확인 없이 바로 보낸다', (tester) async {
    final setup = CustomerTestSetup((options, body) {
      switch ('${options.method} ${options.path}') {
        case 'GET /v1/shops/3/pets/11':
          return FakeResponse(
            statusCode: 200,
            data: petDetailJson(
              pet: petJson(passedAwayAt: '2026-09-22T01:00:00Z'),
            ),
          );
        case 'DELETE /v1/shops/3/pets/11/passed-away':
          return FakeResponse(statusCode: 200, data: petDetailJson());
      }
      if (_isGuardianLink(options)) return _notLinked;
      fail('예상하지 못한 요청: ${options.method} ${options.path}');
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);

    await _chooseAction(tester, AppStrings.unmarkResting);

    expect(setup.calls, contains('DELETE /v1/shops/3/pets/11/passed-away'));
  });

  testWidgets('저절로 쉬는 아이 — 칩과 한 줄이 보이고, 버튼은 [쉬는 아이로 두기]다', (tester) async {
    final setup = CustomerTestSetup((options, body) {
      if (options.method == 'GET' && options.path == '/v1/shops/3/pets/11') {
        return FakeResponse(
          statusCode: 200,
          data: petDetailJson(resting: true, restAfterMonths: 6),
        );
      }
      if (_isGuardianLink(options)) return _notLinked;
      fail('예상하지 못한 요청: ${options.method} ${options.path}');
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);

    expect(find.text(AppStrings.restingBadge), findsOneWidget);
    expect(find.text(AppStrings.restingAutoLine(6)), findsOneWidget);
    // 막는 것은 직접 쉬게 둔 아이뿐 — 동의 줄이 그대로 있다.
    expect(find.byType(GroomingConsentRow), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(AppStrings.more));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.markResting), findsOneWidget);
    expect(find.text(AppStrings.unmarkResting), findsNothing);
  });

  testWidgets('직접 쉬게 둔 아이 — 칩은 있고 한 줄은 없다, 버튼은 [쉬는 아이에서 되돌리기]다', (
    tester,
  ) async {
    final setup = CustomerTestSetup((options, body) {
      if (options.method == 'GET' && options.path == '/v1/shops/3/pets/11') {
        return FakeResponse(
          statusCode: 200,
          data: petDetailJson(
            pet: petJson(passedAwayAt: '2026-09-22T01:00:00Z'),
            resting: true,
            restAfterMonths: 6,
          ),
        );
      }
      if (_isGuardianLink(options)) return _notLinked;
      fail('예상하지 못한 요청: ${options.method} ${options.path}');
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);

    expect(find.text(AppStrings.restingBadge), findsOneWidget);
    expect(find.text(AppStrings.restingAutoLine(6)), findsNothing);
    expect(find.byType(GroomingConsentRow), findsNothing);
    await tester.tap(find.bySemanticsLabel(AppStrings.more));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.unmarkResting), findsOneWidget);
    expect(find.text(AppStrings.markResting), findsNothing);
  });

  testWidgets('rest_after_months 가 없으면 한 줄을 그리지 않는다', (tester) async {
    final setup = CustomerTestSetup((options, body) {
      if (options.method == 'GET' && options.path == '/v1/shops/3/pets/11') {
        return FakeResponse(statusCode: 200, data: petDetailJson(resting: true));
      }
      if (_isGuardianLink(options)) return _notLinked;
      fail('예상하지 못한 요청: ${options.method} ${options.path}');
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);

    expect(find.text(AppStrings.restingBadge), findsOneWidget);
    expect(find.textContaining('개월'), findsNothing);
  });

  testWidgets('형제 줄 — 저절로 쉬는 형제에게도 칩이 보인다', (tester) async {
    final setup = CustomerTestSetup((options, body) {
      if (options.method == 'GET' && options.path == '/v1/shops/3/pets/11') {
        return FakeResponse(
          statusCode: 200,
          data: petDetailJson(
            siblings: [siblingJson(passedAway: false, resting: true)],
          ),
        );
      }
      if (_isGuardianLink(options)) return _notLinked;
      fail('예상하지 못한 요청: ${options.method} ${options.path}');
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);

    await tester.scrollUntilVisible(find.text('두부'), 200);
    expect(find.text(AppStrings.restingBadge), findsOneWidget);
  });

  testWidgets('쉬는 아이로 두면 다시 읽은 상세로 그린다', (tester) async {
    var passed = false;
    final setup = CustomerTestSetup((options, body) {
      switch ('${options.method} ${options.path}') {
        case 'GET /v1/shops/3/pets/11':
          return FakeResponse(
            statusCode: 200,
            data: petDetailJson(
              pet: petJson(
                passedAwayAt: passed ? '2026-09-22T01:00:00Z' : null,
              ),
              resting: passed,
            ),
          );
        case 'POST /v1/shops/3/pets/11/passed-away':
          passed = true;
          // 쓰기의 응답은 그리지 않는다 — resting 이 거짓이다.
          return FakeResponse(
            statusCode: 200,
            data: petDetailJson(resting: false),
          );
      }
      if (_isGuardianLink(options)) return _notLinked;
      fail('예상하지 못한 요청: ${options.method} ${options.path}');
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);
    expect(find.text(AppStrings.restingBadge), findsNothing);

    await _chooseAction(tester, AppStrings.markResting);
    await tester.tap(_button(AppStrings.markResting));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.restingBadge), findsOneWidget);
  });

  testWidgets('저절로 쉬는 아이를 직접 쉬게 두면 한 줄이 사라지고 버튼이 되돌리기로 바뀐다', (tester) async {
    var passed = false;
    final setup = CustomerTestSetup((options, body) {
      switch ('${options.method} ${options.path}') {
        case 'GET /v1/shops/3/pets/11':
          return FakeResponse(
            statusCode: 200,
            data: petDetailJson(
              pet: petJson(
                passedAwayAt: passed ? '2026-09-22T01:00:00Z' : null,
              ),
              resting: true,
              restAfterMonths: 6,
            ),
          );
        case 'POST /v1/shops/3/pets/11/passed-away':
          passed = true;
          return FakeResponse(statusCode: 200, data: petDetailJson());
      }
      if (_isGuardianLink(options)) return _notLinked;
      fail('예상하지 못한 요청: ${options.method} ${options.path}');
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);
    expect(find.text(AppStrings.restingAutoLine(6)), findsOneWidget);

    await _chooseAction(tester, AppStrings.markResting);
    await tester.tap(_button(AppStrings.markResting));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.restingBadge), findsOneWidget);
    expect(find.text(AppStrings.restingAutoLine(6)), findsNothing);
    await tester.tap(find.bySemanticsLabel(AppStrings.more));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.unmarkResting), findsOneWidget);
    expect(find.text(AppStrings.markResting), findsNothing);
  });

  testWidgets('오래 안 온 아이를 되돌리면 칩은 남고 한 줄이 생기며 버튼이 쉬는 아이로 두기로 바뀐다', (
    tester,
  ) async {
    var passed = true;
    final setup = CustomerTestSetup((options, body) {
      switch ('${options.method} ${options.path}') {
        case 'GET /v1/shops/3/pets/11':
          return FakeResponse(
            statusCode: 200,
            data: petDetailJson(
              pet: petJson(
                passedAwayAt: passed ? '2026-09-22T01:00:00Z' : null,
              ),
              resting: true,
              restAfterMonths: 6,
            ),
          );
        case 'DELETE /v1/shops/3/pets/11/passed-away':
          passed = false;
          // 쓰기의 응답은 resting = passed_away 라 그리지 않는다.
          return FakeResponse(
            statusCode: 200,
            data: petDetailJson(resting: false),
          );
      }
      if (_isGuardianLink(options)) return _notLinked;
      fail('예상하지 못한 요청: ${options.method} ${options.path}');
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);
    expect(find.text(AppStrings.restingAutoLine(6)), findsNothing);

    await _chooseAction(tester, AppStrings.unmarkResting);

    expect(find.text(AppStrings.restingBadge), findsOneWidget);
    expect(find.text(AppStrings.restingAutoLine(6)), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(AppStrings.more));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.markResting), findsOneWidget);
    expect(find.text(AppStrings.unmarkResting), findsNothing);
  });

  testWidgets('삭제는 확인을 거쳐 보내고, 끝나면 앞 화면으로 돌아간다', (tester) async {
    final setup = CustomerTestSetup((options, body) {
      switch ('${options.method} ${options.path}') {
        case 'GET /v1/shops/3/pets/11':
          return FakeResponse(statusCode: 200, data: petDetailJson());
        case 'DELETE /v1/shops/3/pets/11':
          return const FakeResponse(statusCode: 204);
      }
      if (_isGuardianLink(options)) return _notLinked;
      fail('예상하지 못한 요청: ${options.method} ${options.path}');
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);

    await _chooseAction(tester, AppStrings.deletePet);
    await tester.tap(_button(AppStrings.delete));
    await tester.pumpAndSettle();

    expect(
      setup.calls.where((c) => c == 'DELETE /v1/shops/3/pets/11'),
      hasLength(1),
    );
    expect(find.byKey(ScreenKeys.petDetail), findsNothing);
    expect(find.byKey(ScreenKeys.home), findsOneWidget);
    // 지운 아이의 상세를 다시 부르지 않는다(404 가 잠깐 보이지 않게).
    expect(
      setup.calls.where((c) => c == 'GET /v1/shops/3/pets/11'),
      hasLength(1),
    );
  });

  testWidgets('형제 상세를 쌓아 연 뒤 그 형제를 지우면, 돌아온 상세의 형제 목록에서 사라진다', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var deleted = false;
    final setup = CustomerTestSetup((options, body) {
      switch ('${options.method} ${options.path}') {
        case 'GET /v1/shops/3/pets/11':
          return FakeResponse(
            statusCode: 200,
            data: petDetailJson(
              siblings: deleted ? [] : [siblingJson(petId: 12, name: '두부')],
            ),
          );
        case 'GET /v1/shops/3/pets/12':
          return FakeResponse(
            statusCode: 200,
            data: petDetailJson(
              pet: petJson(petId: 12, name: '두부'),
              siblings: [siblingJson(petId: 11, name: '콩이')],
            ),
          );
        case 'DELETE /v1/shops/3/pets/12':
          deleted = true;
          return const FakeResponse(statusCode: 204);
      }
      if (_isGuardianLink(options)) return _notLinked;
      fail('예상하지 못한 요청: ${options.method} ${options.path}');
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);
    // A 상세 위에 C 상세를 쌓아 연다(형제 줄을 눌러 바꿔 끼우는 것과 달리, 뒤로
    // 가면 A 로 돌아온다).
    setup.container.read(routerProvider).push('/pets/12');
    await tester.pumpAndSettle();

    await _chooseAction(tester, AppStrings.deletePet);
    await tester.tap(_button(AppStrings.delete));
    await tester.pumpAndSettle();

    expect(find.byKey(ScreenKeys.petDetail), findsOneWidget);
    expect(find.text('콩이'), findsOneWidget);
    expect(find.text('두부'), findsNothing);
  });

  testWidgets('마지막 반려동물이면(LAST_PET) 문구를 보이고 화면에 남는다', (tester) async {
    final setup = CustomerTestSetup((options, body) {
      switch ('${options.method} ${options.path}') {
        case 'GET /v1/shops/3/pets/11':
          return FakeResponse(statusCode: 200, data: petDetailJson());
        case 'DELETE /v1/shops/3/pets/11':
          return const FakeResponse(
            statusCode: 409,
            data: {'code': 'LAST_PET', 'message': 'x'},
          );
      }
      if (_isGuardianLink(options)) return _notLinked;
      fail('예상하지 못한 요청: ${options.method} ${options.path}');
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);

    await _chooseAction(tester, AppStrings.deletePet);
    await tester.tap(_button(AppStrings.delete));
    await tester.pumpAndSettle();

    expect(find.textContaining('고객을 삭제'), findsOneWidget);
    expect(find.byKey(ScreenKeys.petDetail), findsOneWidget);
  });

  testWidgets('쓰기가 도는 동안 수정·더 보기를 막는다(연타 방지)', (tester) async {
    final gate = Completer<FakeResponse>();
    final setup = CustomerTestSetup((options, body) {
      switch ('${options.method} ${options.path}') {
        case 'GET /v1/shops/3/pets/11':
          return FakeResponse(
            statusCode: 200,
            data: petDetailJson(
              pet: petJson(passedAwayAt: '2026-09-22T01:00:00Z'),
            ),
          );
        case 'DELETE /v1/shops/3/pets/11/passed-away':
          return gate.future;
      }
      if (_isGuardianLink(options)) return _notLinked;
      fail('예상하지 못한 요청: ${options.method} ${options.path}');
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);

    await _chooseAction(tester, AppStrings.unmarkResting);
    await tester.tap(find.bySemanticsLabel(AppStrings.more));
    await tester.pumpAndSettle();

    expect(
      find.text(AppStrings.unmarkResting),
      findsNothing,
      reason: '시트가 열리지 않는다',
    );
    expect(
      tester.widget<AppButton>(_button(AppStrings.edit)).onPressed,
      isNull,
    );
    gate.complete(FakeResponse(statusCode: 200, data: petDetailJson()));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AppButton>(_button(AppStrings.edit)).onPressed,
      isNotNull,
    );
  });

  testWidgets('같은 보호자의 다른 아이로 옮기면 화면을 바꿔 끼워, 뒤로 가면 앞 화면이다', (tester) async {
    final setup = CustomerTestSetup((options, body) {
      switch ('${options.method} ${options.path}') {
        case 'GET /v1/shops/3/pets/11':
          return FakeResponse(
            statusCode: 200,
            data: petDetailJson(siblings: [siblingJson(petId: 12, name: '두부')]),
          );
        case 'GET /v1/shops/3/pets/12':
          return FakeResponse(
            statusCode: 200,
            data: petDetailJson(
              pet: petJson(petId: 12, name: '두부', breed: '푸들'),
              siblings: [siblingJson(petId: 11, name: '콩이')],
            ),
          );
      }
      if (_isGuardianLink(options)) return _notLinked;
      fail('예상하지 못한 요청: ${options.method} ${options.path}');
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);

    // 형제 줄은 목록 아래쪽에 있다 — 보일 때까지 내린다.
    await tester.scrollUntilVisible(find.text('두부'), 200);
    await tester.tap(find.text('두부'));
    await tester.pumpAndSettle();
    expect(find.textContaining('푸들'), findsOneWidget);

    await tester.tap(find.byType(AppBackButton));
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.home), findsOneWidget);
  });

  testWidgets('조회가 실패하면 뒤로 가기와 다시 시도가 보이고, 다시 시도하면 나온다', (tester) async {
    var calls = 0;
    final setup = CustomerTestSetup((options, body) {
      // 홈(캘린더 탭)의 요청은 세지 않는다.
      if (!options.path.contains('/pets/')) {
        return const FakeResponse(statusCode: 500, data: 'x');
      }
      calls++;
      if (calls == 1) {
        throw DioException.connectionError(
          requestOptions: options,
          reason: '연결 실패',
        );
      }
      return FakeResponse(statusCode: 200, data: petDetailJson());
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);

    expect(find.byType(AppBackButton), findsOneWidget);
    expect(find.text('콩이'), findsNothing);

    await tester.tap(_button(AppStrings.retry));
    await tester.pumpAndSettle();
    expect(find.text('콩이'), findsOneWidget);
  });

  testWidgets('NOT_A_MEMBER 면 내 정보를 다시 불러온다(C5)', (tester) async {
    final setup = CustomerTestSetup((options, body) {
      // 홈(캘린더 탭)의 요청은 그냥 실패시킨다 — 내 정보 재조회를 부르지 않게.
      if (!options.path.contains('/pets/')) {
        return const FakeResponse(statusCode: 500, data: 'x');
      }
      return const FakeResponse(
        statusCode: 403,
        data: {'code': 'NOT_A_MEMBER', 'message': 'x'},
      );
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);

    expect(setup.gateway.refreshMeCallCount, 1);
  });

  testWidgets('반려동물 상세 골든 — 기본 탭', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final setup = CustomerTestSetup((options, body) {
      return FakeResponse(
        statusCode: 200,
        data: petDetailJson(siblings: [siblingJson(petId: 12, name: '두부')]),
      );
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);

    await expectLater(
      find.byKey(ScreenKeys.petDetail),
      matchesGoldenFile('goldens/pet_detail.png'),
    );
  });

  testWidgets('반려동물 상세 골든 — 보호자 탭, 보호자 계정 연결됨', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final setup = CustomerTestSetup((options, body) {
      switch ('${options.method} ${options.path}') {
        case 'GET /v1/shops/3/customers/7':
          return FakeResponse(statusCode: 200, data: customerDetailJson());
        case 'GET /v1/shops/3/customers/7/guardian-link':
          return FakeResponse(statusCode: 200, data: guardianLinkJson());
      }
      return FakeResponse(statusCode: 200, data: petDetailJson());
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);
    await tester.tap(find.text(AppStrings.petTabOwner));
    await tester.pumpAndSettle();
    // 연결 줄이 화면 안에 오게 올린다.
    await tester.scrollUntilVisible(
      find.text('11월 13일에 보호자 계정 연결됨'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byKey(ScreenKeys.petDetail),
      matchesGoldenFile('goldens/pet_owner_tab_linked.png'),
    );
  });

  testWidgets('프로필 사진을 크게 보이고, [기록] 탭은 visit 가 꽂은 그 아이의 기록을 보인다', (
    tester,
  ) async {
    const photo = 'http://media.test/b/thumb/shops/3/51.jpg?sig=a';
    final images = FakeMediaImages();
    final setup = CustomerTestSetup(
      (options, body) => FakeResponse(
        statusCode: 200,
        data: petDetailJson(pet: petJson(photo: photo)),
      ),
      overrides: [
        mediaImagesProvider.overrideWithValue(images),
        petRecordsPlugProvider.overrideWithValue(
          (petId) => Text('기록 자리 $petId'),
        ),
      ],
    );
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);

    expect(
      tester.widget<AppPhotoTile>(find.byType(AppPhotoTile)).image,
      same(images.image),
    );
    expect(images.urls.toSet(), {photo});

    await tester.tap(find.text(AppStrings.petTabRecords));
    await tester.pumpAndSettle();
    expect(find.text('기록 자리 11'), findsOneWidget);
  });

  testWidgets('[기록] 탭 위의 줄을 누르면 그 아이로 좁힌 기록 찾기가 열린다', (tester) async {
    final setup = CustomerTestSetup(
      (options, body) => FakeResponse(statusCode: 200, data: petDetailJson()),
      overrides: [
        petRecordsPlugProvider.overrideWithValue((petId) => Text('기록 자리 $petId')),
      ],
    );
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);
    expect(find.text(AppStrings.petRecordsSearch), findsNothing); // 다른 탭에는 없다

    await tester.tap(find.text(AppStrings.petTabRecords));
    await tester.pumpAndSettle();
    expect(find.text('기록 자리 11'), findsOneWidget);
    await tester.tap(find.text(AppStrings.petRecordsSearch));
    await tester.pumpAndSettle();

    expect(find.byKey(ScreenKeys.search), findsOneWidget);
    final location = setup.container.read(routerProvider).state.uri;
    expect(location.path, '/search');
    expect(location.queryParameters, {'pet_id': '11', 'pet': '콩이'});
    expect(find.text('콩이의 기록에서'), findsOneWidget);
  });

  testWidgets('[기록] 탭 맨 위에 교육 프로그램 자리가 기록에서 찾기 위에 있다', (tester) async {
    final passed = <bool>[];
    final setup = CustomerTestSetup(
      (options, body) => FakeResponse(
        statusCode: 200,
        data: petDetailJson(pet: petJson(passedAwayAt: '2026-12-01T00:00:00+09:00')),
      ),
      overrides: [
        petRecordsPlugProvider.overrideWithValue((petId) => Text('기록 자리 $petId')),
        petProgramsPlugProvider.overrideWithValue((petId, {required passedAway}) {
          passed.add(passedAway);
          return Text('프로그램 자리 $petId');
        }),
      ],
    );
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);
    expect(find.text('프로그램 자리 11'), findsNothing); // 다른 탭에는 없다

    await tester.tap(find.text(AppStrings.petTabRecords));
    await tester.pumpAndSettle();

    final programs = tester.getTopLeft(find.text('프로그램 자리 11')).dy;
    final search = tester.getTopLeft(find.text(AppStrings.petRecordsSearch)).dy;
    final records = tester.getTopLeft(find.text('기록 자리 11')).dy;
    expect(programs, lessThan(search));
    expect(search, lessThan(records));
    expect(passed.last, isTrue);
  });

  testWidgets('recordsTab 으로 열면 [기록] 탭이다', (tester) async {
    final setup = CustomerTestSetup(
      (options, body) => FakeResponse(statusCode: 200, data: petDetailJson()),
      overrides: [
        petRecordsPlugProvider.overrideWithValue((petId) => Text('기록 자리 $petId')),
      ],
    );
    addTearDown(setup.container.dispose);
    await tester.pumpWidget(customerRouterApp(setup.container));
    await tester.pumpAndSettle();
    setup.container.read(routerProvider).push('/pets/11?tab=records');
    await tester.pumpAndSettle();

    expect(PetDetailScreen.recordsTab, 3);
    expect(tester.widget<AppSegment>(find.byType(AppSegment)).currentIndex, PetDetailScreen.recordsTab);
    expect(find.text('기록 자리 11'), findsOneWidget);
  });

  testWidgets('tab=owner 로 열면 [보호자] 탭이 먼저 보인다', (tester) async {
    final setup = CustomerTestSetup(
      (options, body) => FakeResponse(statusCode: 200, data: petDetailJson()),
    );
    addTearDown(setup.container.dispose);
    await tester.pumpWidget(customerRouterApp(setup.container));
    await tester.pumpAndSettle();
    setup.container.read(routerProvider).push('/pets/11?tab=owner');
    await tester.pumpAndSettle();
    expect(tester.widget<AppSegment>(find.byType(AppSegment)).currentIndex, PetDetailScreen.ownerTab);

    setup.container.read(routerProvider).pop();
    await tester.pumpAndSettle();
    setup.container.read(routerProvider).push('/pets/11?tab=nonsense');
    await tester.pumpAndSettle();
    expect(tester.widget<AppSegment>(find.byType(AppSegment)).currentIndex, 0);
  });

  testWidgets('당겨서 새로고침하면 상세와 보호자를 다시 읽고 [기록] 탭도 다시 읽게 한다', (tester) async {
    final refreshed = <int>[];
    final setup = CustomerTestSetup((options, body) {
      switch ('${options.method} ${options.path}') {
        case 'GET /v1/shops/3/pets/11':
          return FakeResponse(statusCode: 200, data: petDetailJson());
        case 'GET /v1/shops/3/customers/7':
          return FakeResponse(statusCode: 200, data: customerDetailJson());
      }
      if (_isGuardianLink(options)) return _notLinked;
      fail('예상하지 못한 요청: ${options.method} ${options.path}');
    }, overrides: [
      petRecordsRefreshPlugProvider.overrideWithValue(refreshed.add),
    ]);
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);
    await tester.tap(find.text(AppStrings.petTabOwner));
    await tester.pumpAndSettle();

    await tester.fling(find.text('콩이'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(
      setup.calls.where((c) => c == 'GET /v1/shops/3/pets/11'),
      hasLength(2),
    );
    expect(
      setup.calls.where((c) => c == 'GET /v1/shops/3/customers/7'),
      hasLength(2),
    );
    expect(refreshed, [11]);
  });

  testWidgets('보호자 탭을 불러오지 못하면 탭 안에서 원인 문구와 [다시 시도]', (tester) async {
    var failOwner = true;
    final setup = CustomerTestSetup((options, body) {
      switch ('${options.method} ${options.path}') {
        case 'GET /v1/shops/3/pets/11':
          return FakeResponse(statusCode: 200, data: petDetailJson());
        case 'GET /v1/shops/3/customers/7':
          return failOwner
              ? const FakeResponse(statusCode: 503, data: 'x')
              : FakeResponse(statusCode: 200, data: customerDetailJson());
      }
      if (_isGuardianLink(options)) return _notLinked;
      fail('예상하지 못한 요청: ${options.method} ${options.path}');
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);
    await tester.tap(find.text(AppStrings.petTabOwner));
    await tester.pumpAndSettle();
    expect(
      find.text('잠시 문제가 생겼어요. 조금 뒤에 다시 해 주세요.'),
      findsOneWidget,
    );

    failOwner = false;
    await tester.tap(_button(AppStrings.retry));
    await tester.pumpAndSettle();
    expect(find.text('010-1234-5678'), findsOneWidget);
  });

  // 큰 글자 그림(tool/shoot_text_scales.sh) — 보통의 flutter test 에서는 등록되지 않는다.
  scaleShots('5-pet-detail', ScreenKeys.petDetail, (tester) async {
    final setup = CustomerTestSetup((options, body) {
      return FakeResponse(
        statusCode: 200,
        data: petDetailJson(siblings: [siblingJson(petId: 12, name: '두부')]),
      );
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);
  });

  // 좁은 폰과 큰 글자에서 넘치지 않는지(그림은 tool/shoot_text_scales.sh — test/support/scale_shots.dart).
  layoutShots('value-pet-owner', ScreenKeys.petDetail, height: 1400, (tester) async {
    final setup = CustomerTestSetup((options, body) {
      switch ('${options.method} ${options.path}') {
        case 'GET /v1/shops/3/customers/7':
          return FakeResponse(statusCode: 200, data: customerDetailJson());
        case 'GET /v1/shops/3/customers/7/guardian-link':
          return FakeResponse(statusCode: 200, data: guardianLinkJson(familyCount: 2));
      }
      return FakeResponse(statusCode: 200, data: petDetailJson());
    });
    addTearDown(setup.container.dispose);
    await _openPet(tester, setup, 11);
    await tester.tap(find.text(AppStrings.petTabOwner));
    await tester.pumpAndSettle();
  });
}
