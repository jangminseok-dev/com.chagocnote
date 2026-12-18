import 'package:chagocnote/core/plugs/pet_records_plug.dart';
import 'package:chagocnote/core/router/app_router.dart';
import 'package:chagocnote/core/time/today_provider.dart';
import 'package:chagocnote/design/widgets/app_button.dart';
import 'package:chagocnote/design/widgets/app_switch.dart';
import 'package:chagocnote/features/visit/screens/pet_programs_section.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/customer_fixtures.dart';
import '../../../support/customer_test_app.dart';
import '../../../support/fake_http_client_adapter.dart';
import '../../../support/visit_fixtures.dart';
import '../../../support/visit_test_backend.dart';
import '../../../support/scale_shots.dart';
import 'package:chagocnote/core/router/screen_keys.dart';

const _listPath = '/v1/shops/3/pets/11/training-programs';

/// 반려동물 11 의 [기록] 탭을 연다 — 프로그램 자리는 이 파일의 위젯, 피드 자리는 비워 둔다.
Future<(CustomerTestSetup, VisitTestBackend, List<Map<String, dynamic>>)> _open(
  WidgetTester tester, {
  FakeResponse? list,
  bool passedAway = false,
}) async {
  final posts = <Map<String, dynamic>>[];
  final backend = VisitTestBackend({
    'GET /v1/shops/3/pets/11': (o, b) => FakeResponse(
      statusCode: 200,
      data: petDetailJson(
        pet: petJson(passedAwayAt: passedAway ? '2026-12-01T00:00:00+09:00' : null),
      ),
    ),
    'GET $_listPath': (o, b) => list ?? FakeResponse(statusCode: 200, data: programListJson()),
    'POST $_listPath': (o, body) {
      posts.add(bodyOf(body));
      return FakeResponse(
        statusCode: 201,
        data: programJson(id: 40, title: '산책 교정', name: '산책 교정'),
      );
    },
    'GET /v1/shops/3/training-programs/40': (o, b) =>
        FakeResponse(statusCode: 200, data: programJson(id: 40, title: '산책 교정', name: '산책 교정')),
    'GET /v1/shops/3/training-programs/31': (o, b) =>
        FakeResponse(statusCode: 200, data: programJson()),
    'GET /v1/shops/3/training-programs/32': (o, b) =>
        FakeResponse(statusCode: 200, data: programJson(id: 32, title: '옛 프로그램')),
  });
  final setup = CustomerTestSetup(
    backend.call,
    overrides: [
      todayProvider.overrideWithValue(DateTime(2026, 12, 10)),
      petRecordsPlugProvider.overrideWithValue((petId) => const SizedBox.shrink()),
      petProgramsPlugProvider.overrideWithValue(
        (petId, {required passedAway}) =>
            PetProgramsSection(petId: petId, passedAway: passedAway),
      ),
    ],
  );
  addTearDown(setup.container.dispose);
  useTallView(tester);
  await pushOnHome<Object?>(tester, setup, '/pets/11?tab=records');
  await settle(tester);
  return (setup, backend, posts);
}

String _path(CustomerTestSetup setup) =>
    setup.container.read(routerProvider).state.uri.path;

void main() {
  testWidgets('프로그램이 없으면 교육 프로그램 만들기 한 줄뿐이다', (tester) async {
    await _open(tester);

    expect(find.text(AppStrings.programCreate), findsOneWidget);
    expect(find.textContaining('끝난 프로그램'), findsNothing);
    expect(find.textContaining('회차'), findsNothing);
    // 줄 높이는 찾기 줄과 같은 44 다.
    expect(tester.getSize(find.byKey(const ValueKey('program-row-create'))).height, 44);
  });

  testWidgets('진행 중인 프로그램마다 이름과 회차가 보이고 누르면 프로그램 화면으로 간다', (tester) async {
    final (setup, _, _) = await _open(
      tester,
      list: FakeResponse(
        statusCode: 200,
        data: programListJson(
          programs: [
            programSummaryJson(id: 31, title: '입질 없는 미용', sessionCount: 4),
            programSummaryJson(id: 33, title: '산책 교정', sessionCount: 0),
          ],
        ),
      ),
    );

    expect(find.bySemanticsLabel('입질 없는 미용, 4회차'), findsOneWidget);
    expect(find.text('산책 교정'), findsOneWidget);
    // 진행 중 줄이 위, 만들기가 맨 아래다.
    expect(
      tester.getTopLeft(find.bySemanticsLabel('입질 없는 미용, 4회차')).dy,
      lessThan(tester.getTopLeft(find.text(AppStrings.programCreate)).dy),
    );

    await tester.tap(find.bySemanticsLabel('입질 없는 미용, 4회차'));
    await settle(tester);

    expect(_path(setup), '/training-programs/31');
  });

  testWidgets('끝난 프로그램은 한 줄로 묶이고 시트에서 골라 간다', (tester) async {
    final (setup, _, _) = await _open(
      tester,
      list: FakeResponse(
        statusCode: 200,
        data: programListJson(
          programs: [
            programSummaryJson(id: 32, title: '옛 프로그램', active: false, sessionCount: 2),
            programSummaryJson(id: 34, title: '더 옛 프로그램', active: false),
          ],
        ),
      ),
    );

    expect(find.text(AppStrings.programEndedCount(2)), findsOneWidget);
    expect(find.bySemanticsLabel('옛 프로그램, 2회차'), findsNothing);

    await tester.tap(find.text(AppStrings.programEndedCount(2)));
    await settle(tester);
    expect(find.bySemanticsLabel('옛 프로그램, 2회차'), findsOneWidget);
    expect(find.text('더 옛 프로그램'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('옛 프로그램, 2회차'));
    await settle(tester);

    expect(_path(setup), '/training-programs/32');
  });

  testWidgets('끝난 프로그램이 많으면 시트를 굴려 마지막 줄을 고른다(폭 320·높이 640)', (tester) async {
    // 열여섯 줄 — 줄 목록이 굴러가지 않으면 시트가 화면보다 길다.
    final (setup, _, _) = await _open(
      tester,
      list: FakeResponse(
        statusCode: 200,
        data: programListJson(
          programs: [
            for (var i = 0; i < 16; i++)
              programSummaryJson(
                id: 100 + i,
                title: '옛 프로그램 $i',
                active: false,
              ),
          ],
        ),
      ),
    );
    tester.view.physicalSize = const Size(320, 640);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text(AppStrings.programEndedCount(16)));
    await tester.tap(find.text(AppStrings.programEndedCount(16)));
    await settle(tester);
    final last = find.text('옛 프로그램 15');
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();
    await tester.tap(last);
    await settle(tester);

    expect(_path(setup), '/training-programs/115');
  });

  testWidgets('만들면 프로그램 화면으로 간다', (tester) async {
    final (setup, _, posts) = await _open(
      tester,
      list: FakeResponse(statusCode: 200, data: programListJson(unlinkedCount: 1)),
    );

    await tester.tap(find.text(AppStrings.programCreate));
    await settle(tester);
    expect(tester.widget<AppSwitch>(find.byType(AppSwitch)).value, isTrue);
    await tester.enterText(find.byKey(const ValueKey('program-create-name')), '산책 교정');
    await tester.tap(
      find.byWidgetPredicate((w) => w is AppButton && w.label == AppStrings.programCreateSubmit),
    );
    await settle(tester);

    expect(posts.single, {'name': '산책 교정', 'attach_past': true});
    expect(_path(setup), '/training-programs/40');
  });

  testWidgets('직접 쉬게 둔 아이에게는 만들기 줄이 없고 있던 프로그램은 보인다', (tester) async {
    await _open(
      tester,
      passedAway: true,
      list: FakeResponse(
        statusCode: 200,
        data: programListJson(programs: [programSummaryJson(sessionCount: 1)]),
      ),
    );

    expect(find.bySemanticsLabel('입질 없는 미용, 1회차'), findsOneWidget);
    expect(find.text(AppStrings.programCreate), findsNothing);
  });

  testWidgets('직접 쉬게 둔 아이에게 프로그램도 없으면 아무것도 없다', (tester) async {
    await _open(tester, passedAway: true);

    expect(find.text(AppStrings.programCreate), findsNothing);
    expect(find.byKey(const ValueKey('program-row-create')), findsNothing);
  });

  testWidgets('읽지 못하면 아무것도 없다 — 문구도 다시 시도도 없다', (tester) async {
    await _open(
      tester,
      list: const FakeResponse(
        statusCode: 500,
        data: {'code': 'INTERNAL', 'message': 'x'},
      ),
    );

    expect(find.text(AppStrings.programCreate), findsNothing);
    expect(find.text(AppStrings.retry), findsNothing);
    expect(find.byKey(const ValueKey('program-row-create')), findsNothing);
  });

  testWidgets('읽는 중에는 아무것도 없다', (tester) async {
    useTallView(tester);
    final setup = CustomerTestSetup(
      VisitTestBackend({
        'GET /v1/shops/3/pets/11': (o, b) =>
            FakeResponse(statusCode: 200, data: petDetailJson()),
        'GET $_listPath': (o, b) => Future<FakeResponse>.delayed(
          const Duration(seconds: 30),
          () => FakeResponse(statusCode: 200, data: programListJson()),
        ),
      }).call,
      overrides: [
        petRecordsPlugProvider.overrideWithValue((petId) => const SizedBox.shrink()),
        petProgramsPlugProvider.overrideWithValue(
          (petId, {required passedAway}) =>
              PetProgramsSection(petId: petId, passedAway: passedAway),
        ),
      ],
    );
    addTearDown(setup.container.dispose);
    await pushOnHome<Object?>(tester, setup, '/pets/11?tab=records');
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(AppStrings.programCreate), findsNothing);
    await tester.pump(const Duration(seconds: 31));
  });

  // 좁은 폰과 큰 글자에서 넘치지 않는지(그림은 tool/shoot_text_scales.sh — test/support/scale_shots.dart).
  layoutShots('value-pet-programs', ScreenKeys.petDetail, height: 900, (tester) async {
    await _open(
      tester,
      list: FakeResponse(
        statusCode: 200,
        data: programListJson(
          programs: [
            programSummaryJson(id: 31, title: '입질 없는 미용', sessionCount: 4),
            programSummaryJson(id: 33, title: '드라이기 소리에 익숙해지기', sessionCount: 12),
            programSummaryJson(id: 34, title: '산책 교정', sessionCount: 0),
          ],
        ),
      ),
    );
  });
}
