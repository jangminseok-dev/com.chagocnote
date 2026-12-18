// 반복 예약의 수정·옮기기(⑭-2) — 이 예약만 / 이후 전부, 가족 고르기, 걸린 회차, 보낼 글.
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/core/time/today_provider.dart';
import 'package:chagocnote/design/widgets/app_button.dart';
import 'package:chagocnote/features/visit/screens/send_bundle_sheet.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/customer_fixtures.dart';
import '../../../support/customer_test_app.dart';
import '../../../support/fake_http_client_adapter.dart';
import '../../../support/scale_shots.dart';
import '../../../support/visit_fixtures.dart';
import '../../../support/visit_test_backend.dart';

final _today = [todayProvider.overrideWithValue(DateTime(2026, 9, 23))];

/// 두부(101) 반복 예약. [withBori] 면 같은 회차의 보리(102)가 있다. 옮기기·고치기는 [conflictsOnce] 를 차례로
/// 한 번씩 409 로 돌려준 뒤 받아 준다.
class _Server {
  _Server({this.series = true, this.withBori = false, this.conflictsOnce = const [], this.notice = const []});

  final bool series;
  final bool withBori;
  final List<List<Map<String, dynamic>>> conflictsOnce;
  final List<Map<String, dynamic>> notice;
  final writes = <(String, Map<String, dynamic>)>[];
  var _answered = 0;

  FakeResponse _write(String path, Uint8List? body, Map<String, dynamic> ok) {
    writes.add((path, bodyOf(body)));
    if (_answered < conflictsOnce.length) {
      return FakeResponse(statusCode: 409, data: seriesConflictJson(conflictsOnce[_answered++]));
    }
    return FakeResponse(statusCode: 200, data: {...ok, 'notice': notice});
  }

  VisitTestBackend backend() => VisitTestBackend({
    'GET /v1/shops/3/visits/101': (o, b) => FakeResponse(
      statusCode: 200,
      data: visitDetailJson(
        visit: visitJson(),
        group: [if (withBori) visitJson(visitId: 102, pet: visitPetJson(petId: 12, name: '보리'))],
        series: series ? seriesBriefJson(position: 1) : null,
      ),
    ),
    'GET /v1/shops/3/customers/7': (o, b) => FakeResponse(
      statusCode: 200,
      data: customerDetailJson(
        customer: customerJson(name: '이수진'),
        pets: [petJson(petId: 11, name: '두부'), petJson(petId: 12, name: '보리')],
      ),
    ),
    'PUT /v1/shops/3/visits/101': (o, b) =>
        _write('PUT', b, {'visit': visitJson(), 'warnings': <String>[]}),
    'POST /v1/shops/3/visits/reschedule': (o, b) => _write('reschedule', b, savedJson([visitJson()])),
  });
}

Future<Closed<Object?>> _open(WidgetTester tester, _Server server) {
  final setup = CustomerTestSetup(server.backend().call, overrides: _today);
  addTearDown(setup.container.dispose);
  useTallView(tester);
  return pushOnHome<Object?>(tester, setup, '/visits/101/edit');
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settle(tester);
}

Finder _button(String label) => find.byWidgetPredicate((w) => w is AppButton && w.label == label);

Future<void> _moveTo16AndSave(WidgetTester tester) async {
  await _tap(tester, find.bySemanticsLabel('16:00').first);
  await _tap(tester, _button(AppStrings.save));
}

void main() {
  testWidgets('묶음이 아니면 범위 시트가 없다', (tester) async {
    final server = _Server(series: false);
    await _open(tester, server);
    await _moveTo16AndSave(tester);
    expect(find.text(AppStrings.seriesChangeQuestion), findsNothing);
    expect(server.writes.single.$1, 'PUT');
    expect(server.writes.single.$2.containsKey('scope'), isFalse);
  });

  testWidgets('이 예약만이면 지금과 같이 고치기 하나를 범위 칸 없이 보낸다', (tester) async {
    final server = _Server();
    final closed = await _open(tester, server);
    await _moveTo16AndSave(tester);
    expect(find.text(AppStrings.seriesChangeQuestion), findsOneWidget);
    expect(find.text(AppStrings.seriesChangeNote), findsOneWidget);
    await _tap(tester, _button(AppStrings.seriesThisOnly));
    expect(server.writes.single.$1, 'PUT');
    expect(server.writes.single.$2.containsKey('scope'), isFalse);
    expect(closed.closed, isTrue);
  });

  testWidgets('이후 전부에 시각만 바꾸면 옮기기로 보낸다', (tester) async {
    final server = _Server();
    final closed = await _open(tester, server);
    await _moveTo16AndSave(tester);
    await _tap(tester, _button(AppStrings.seriesFollowing));
    expect(server.writes.single.$1, 'reschedule');
    expect(server.writes.single.$2, {
      'visit_ids': [101],
      'starts_at': '2026-10-02T16:00:00+09:00',
      'scope': 'following',
      'family': true,
      'skip_visit_ids': <int>[],
    });
    expect(closed.closed, isTrue);
  });

  testWidgets('이후 전부에 메모를 바꾸면 고치기로 보낸다', (tester) async {
    final server = _Server();
    await _open(tester, server);
    await tester.enterText(find.byType(TextField), '앞발 조심');
    await _tap(tester, _button(AppStrings.save));
    await _tap(tester, _button(AppStrings.seriesFollowing));
    expect(server.writes.single.$1, 'PUT');
    expect(server.writes.single.$2['memo'], '앞발 조심');
    expect(server.writes.single.$2['scope'], 'following');
  });

  testWidgets('이후 전부에 시각과 메모를 함께 바꾸면 고치기 하나에 새 시각을 싣는다', (tester) async {
    final server = _Server();
    final closed = await _open(tester, server);
    await tester.enterText(find.byType(TextField), '앞발 조심');
    await _moveTo16AndSave(tester);
    await _tap(tester, _button(AppStrings.seriesFollowing));
    expect(server.writes.single.$1, 'PUT');
    expect(server.writes.single.$2['starts_at'], '2026-10-02T16:00:00+09:00');
    expect(server.writes.single.$2['memo'], '앞발 조심');
    expect(server.writes.single.$2['scope'], 'following');
    expect(closed.closed, isTrue);
  });

  testWidgets('아이를 바꾸면 범위를 묻지 않고 이 예약만 고친다', (tester) async {
    final server = _Server();
    await _open(tester, server);
    await _tap(tester, find.text('보리').first);
    await _tap(tester, _button(AppStrings.save));
    expect(find.text(AppStrings.seriesChangeQuestion), findsNothing);
    expect(server.writes.single.$2['pet_id'], 12);
    expect(server.writes.single.$2.containsKey('scope'), isFalse);
  });

  testWidgets('가족이면 누구의 것인지 묻고, 두부만은 family false 에 이 방문 하나다. 같이 옮기기는 묻지 않는다', (
    tester,
  ) async {
    final server = _Server(withBori: true);
    await _open(tester, server);
    await _moveTo16AndSave(tester);
    await _tap(tester, _button(AppStrings.seriesFollowing));
    expect(find.text(AppStrings.seriesFamilyChange), findsOneWidget);
    expect(_button('두부, 보리 함께'), findsOneWidget);
    await _tap(tester, _button('두부만'));
    expect(find.text(AppStrings.moveTogetherQuestion('보리')), findsNothing);
    expect(server.writes.single.$2['visit_ids'], [101]);
    expect(server.writes.single.$2['family'], isFalse);
  });

  testWidgets('이 예약만이면 가족을 묻지 않고 지금처럼 같이 옮길지 묻는다', (tester) async {
    final server = _Server(withBori: true);
    await _open(tester, server);
    await _moveTo16AndSave(tester);
    await _tap(tester, _button(AppStrings.seriesThisOnly));
    expect(find.text(AppStrings.seriesFamilyChange), findsNothing);
    expect(find.text(AppStrings.moveTogetherQuestion('보리')), findsOneWidget);
  });

  testWidgets('걸린 회차가 있으면 옮겨 갈 날짜와 까닭을 보이고, 빼고 옮기면 skip_visit_ids 로 다시 보낸다', (tester) async {
    final server = _Server(
      conflictsOnce: [
        [conflictJson(103, '2026-10-30T16:00:00+09:00')],
      ],
    );
    final closed = await _open(tester, server);
    await _moveTo16AndSave(tester);
    await _tap(tester, _button(AppStrings.seriesFollowing));

    expect(find.text(AppStrings.seriesConflictTitle), findsOneWidget);
    expect(find.text('10월 30일 금 16:00'), findsOneWidget);
    expect(find.text(AppStrings.seriesConflictTaken), findsOneWidget);
    await _tap(tester, _button(AppStrings.seriesSkipOne));

    expect(server.writes.map((w) => w.$2['skip_visit_ids']), [<int>[], [103]]);
    expect(closed.closed, isTrue);
  });

  testWidgets('걸린 회차가 둘이면 둘 다 빼고, 다시 걸리면 또 묻는다', (tester) async {
    final server = _Server(
      conflictsOnce: [
        [
          conflictJson(103, '2026-10-30T16:00:00+09:00'),
          conflictJson(105, '2027-09-24T16:00:00+09:00', reason: 'out_of_range'),
        ],
        [conflictJson(107, '2026-11-27T16:00:00+09:00', reason: 'crosses_midnight')],
      ],
    );
    await _open(tester, server);
    await _moveTo16AndSave(tester);
    await _tap(tester, _button(AppStrings.seriesFollowing));
    expect(find.text(AppStrings.seriesConflictOutOfRange), findsOneWidget);
    expect(find.text('2027년 9월 24일 금 16:00'), findsOneWidget);
    await _tap(tester, _button('걸린 2개를 빼고 옮기기'));
    expect(find.text(AppStrings.seriesConflictMidnight), findsOneWidget);
    await _tap(tester, _button(AppStrings.seriesSkipOne));
    expect(server.writes.last.$2['skip_visit_ids'], [103, 105, 107]);
  });

  testWidgets('걸린 회차 시트에서 취소하면 더 보내지 않고 화면에 남는다', (tester) async {
    final server = _Server(
      conflictsOnce: [
        [conflictJson(103, '2026-10-30T16:00:00+09:00')],
      ],
    );
    final closed = await _open(tester, server);
    await _moveTo16AndSave(tester);
    await _tap(tester, _button(AppStrings.seriesFollowing));
    await _tap(tester, _button(AppStrings.cancel));
    expect(server.writes, hasLength(1));
    expect(closed.closed, isFalse);
    expect(find.byKey(ScreenKeys.visitEdit), findsOneWidget);
    expect(tester.widget<AppButton>(_button(AppStrings.save)).onPressed, isNotNull);
  });

  testWidgets('보낼 글이 오면 바뀐 예약 안내 시트를 띄우고, 닫으면 화면도 닫힌다', (tester) async {
    final server = _Server(
      notice: [
        {'kind': 'series_change', 'text': '바뀐 예약 글'},
      ],
    );
    final closed = await _open(tester, server);
    await _moveTo16AndSave(tester);
    await _tap(tester, _button(AppStrings.seriesFollowing));
    expect(find.byType(SendBundleSheet), findsOneWidget);
    expect(find.text(AppStrings.bundlePartSeriesChange), findsOneWidget);
    expect(closed.closed, isFalse);
    await _tap(tester, find.text(AppStrings.bundleLater));
    expect(closed.closed, isTrue);
  });

  layoutShots('value-series-scope-sheet', ScreenKeys.visitEdit, height: 844, target: () => find.byType(BottomSheet), (
    tester,
  ) async {
    await _open(tester, _Server(withBori: true));
    await _moveTo16AndSave(tester);
  });

  layoutShots('value-series-family-sheet', ScreenKeys.visitEdit, height: 844, target: () => find.byType(BottomSheet), (
    tester,
  ) async {
    await _open(tester, _Server(withBori: true));
    await _moveTo16AndSave(tester);
    await _tap(tester, _button(AppStrings.seriesFollowing));
  });

  layoutShots(
    'value-series-conflict-sheet',
    ScreenKeys.visitEdit,
    height: 844,
    target: () => find.byType(BottomSheet),
    (tester) async {
      await _open(
        tester,
        _Server(
          withBori: true,
          conflictsOnce: [
            [
              conflictJson(103, '2026-10-30T16:00:00+09:00'),
              conflictJson(104, '2026-11-27T16:00:00+09:00', petId: 12, reason: 'crosses_midnight'),
              conflictJson(105, '2027-09-24T16:00:00+09:00', reason: 'out_of_range'),
            ],
          ],
        ),
      );
      await _moveTo16AndSave(tester);
      await _tap(tester, _button(AppStrings.seriesFollowing));
      await _tap(tester, _button('두부, 보리 함께'));
    },
  );
}
