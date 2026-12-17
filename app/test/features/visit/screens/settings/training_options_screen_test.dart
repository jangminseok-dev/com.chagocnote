import 'dart:async';

import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/design/widgets/app_button.dart';
import 'package:chagocnote/design/widgets/app_switch.dart';
import 'package:chagocnote/design/widgets/pressable.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/training_settings_server.dart';
import '../../../../support/visit_test_backend.dart';

const _path = '/settings/training/options/activity';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await settle(tester);
}

Finder _row(int id) => find.byKey(ValueKey('option-$id'));
Finder _switchOf(int id) => find.descendant(
  of: _row(id),
  matching: find.byType(AppSwitch),
);
Finder _up(int id) => find.byKey(ValueKey('move-up-$id'));
Finder _down(int id) => find.byKey(ValueKey('move-down-$id'));

/// 보이는 줄의 id 차례.
List<int> _shown(WidgetTester tester, Iterable<int> ids) {
  final tops = {for (final id in ids) id: tester.getTopLeft(_row(id)).dy};
  return (tops.keys.toList()..sort((a, b) => tops[a]!.compareTo(tops[b]!)));
}

bool _enabled(WidgetTester tester, Finder f) =>
    tester.widget<Pressable>(f).onTap != null;

TrainingSettingsServer _server({List<Map<String, dynamic>>? activities}) =>
    TrainingSettingsServer(
      activities:
          activities ??
          [
            optionJson(1, '매트', position: 1),
            optionJson(2, '욕조', position: 2, hidden: true),
            optionJson(3, '놀이', position: 3, code: 'play'),
          ],
    );

void main() {
  testWidgets('항목이 position·id 차례이고 끈 것도 스위치가 꺼진 채 보인다', (tester) async {
    await openTrainingSettings(
      tester,
      _server(
        activities: [
          optionJson(5, '다', position: 2),
          optionJson(4, '나', position: 2),
          optionJson(9, '가', position: 1, hidden: true),
        ],
      ),
      _path,
    );

    expect(find.byKey(ScreenKeys.trainingOptions), findsOneWidget);
    expect(find.text(AppStrings.trainingListActivity), findsOneWidget);
    expect(_shown(tester, [4, 5, 9]), [9, 4, 5]);
    expect(tester.widget<AppSwitch>(_switchOf(9)).value, isFalse);
    expect(tester.widget<AppSwitch>(_switchOf(4)).value, isTrue);
  });

  testWidgets('스위치를 끄면 지금 이름·위치와 바뀐 hidden 만 PUT 으로 나간다', (tester) async {
    final server = _server();
    await openTrainingSettings(tester, server, _path);

    await _tap(tester, _switchOf(1));

    expect(server.putsOf('/training-options/1'), [
      {'label': '매트', 'position': 1, 'hidden': true},
    ]);
    expect(tester.widget<AppSwitch>(_switchOf(1)).value, isFalse);
  });

  testWidgets('줄을 누르면 이름 시트 — 이름을 바꾸면 PUT, 기본 항목에는 지우기가 없다', (tester) async {
    final server = _server();
    await openTrainingSettings(tester, server, _path);

    await _tap(tester, find.descendant(of: _row(3), matching: find.text('놀이')));
    expect(find.text(AppStrings.trainingOptionNameTitle), findsOneWidget);
    expect(find.text(AppStrings.trainingFieldNameTitle), findsNothing);
    expect(find.text(AppStrings.programDelete), findsNothing);
    await tester.enterText(find.byType(TextField), ' 새 놀이 ');
    await _tap(tester, find.widgetWithText(AppButton, AppStrings.save));

    expect(server.putsOf('/training-options/3'), [
      {'label': '새 놀이', 'position': 3, 'hidden': false},
    ]);
    expect(find.text('새 놀이'), findsOneWidget);
  });

  testWidgets('빈 이름은 시트에 문구가 남고 보내지 않는다', (tester) async {
    final server = _server();
    await openTrainingSettings(tester, server, _path);

    await _tap(tester, find.descendant(of: _row(1), matching: find.text('매트')));
    await tester.enterText(find.byType(TextField), '  ');
    await _tap(tester, find.widgetWithText(AppButton, AppStrings.save));

    expect(find.text(AppStrings.settingNameEmpty), findsOneWidget);
    expect(server.writes, isEmpty);
  });

  testWidgets('매장이 더한 항목은 지우기 → 한 번 묻고 DELETE', (tester) async {
    final server = _server();
    await openTrainingSettings(tester, server, _path);

    await _tap(tester, find.descendant(of: _row(1), matching: find.text('매트')));
    await _tap(tester, find.widgetWithText(AppButton, AppStrings.programDelete));
    expect(find.text(AppStrings.trainingOptionRemoveConfirm), findsOneWidget);
    expect(server.writes, isEmpty);

    await _tap(tester, find.widgetWithText(AppButton, AppStrings.programDelete));

    expect(server.writes.map((w) => w.$1), ['DELETE /v1/shops/3/training-options/1']);
    expect(_row(1), findsNothing);
  });

  testWidgets('지우기 확인에서 취소하면 보내지 않는다', (tester) async {
    final server = _server();
    await openTrainingSettings(tester, server, _path);

    await _tap(tester, find.descendant(of: _row(1), matching: find.text('매트')));
    await _tap(tester, find.widgetWithText(AppButton, AppStrings.programDelete));
    await _tap(tester, find.widgetWithText(AppButton, AppStrings.cancel));

    expect(server.writes, isEmpty);
  });

  testWidgets('항목 더하기 → 이름 시트 → POST {list, label}', (tester) async {
    final server = _server();
    await openTrainingSettings(tester, server, _path);

    await _tap(tester, find.widgetWithText(AppButton, AppStrings.trainingOptionAdd));
    await tester.enterText(find.byType(TextField), '  새 항목');
    await _tap(tester, find.widgetWithText(AppButton, AppStrings.save));

    expect(server.writes.single.$1, 'POST /v1/shops/3/training-options');
    expect(server.writes.single.$2, {'list': 'activity', 'label': '새 항목'});
    expect(find.text('새 항목'), findsOneWidget);
  });

  testWidgets('같은 position 인 둘에서 아래 것의 ▲ 는 renumbered 대로 보내고 순서가 바뀐다', (tester) async {
    final server = _server(
      activities: [
        optionJson(1, '가', position: 1),
        optionJson(2, '나', position: 1),
        optionJson(3, '다', position: 2),
      ],
    );
    await openTrainingSettings(tester, server, _path);
    expect(_shown(tester, [1, 2, 3]), [1, 2, 3]);

    await _tap(tester, _up(2));

    // [나, 가, 다] → 0,1,2 — 값이 바뀌는 것(나: 1→0)만 간다.
    expect(server.putsOf('/training-options/'), [
      {'label': '나', 'position': 0, 'hidden': false},
    ]);
    expect(_shown(tester, [1, 2, 3]), [2, 1, 3]);
  });

  testWidgets('보내는 동안 ▲ 를 다시 눌러도 PUT 이 겹치지 않는다', (tester) async {
    final server = _server(
      activities: [
        optionJson(1, '가', position: 0),
        optionJson(2, '나', position: 0),
        optionJson(3, '다', position: 0),
      ],
    );
    server.hold = Completer<void>();
    await openTrainingSettings(tester, server, _path);

    await tester.ensureVisible(_up(3));
    await tester.tap(_up(3));
    await tester.pump(const Duration(milliseconds: 1));
    expect(_enabled(tester, _up(3)), isFalse);
    await tester.tap(_up(3), warnIfMissed: false);
    await tester.tap(_up(2), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 1));

    expect(server.writes, hasLength(1));
    server.hold!.complete();
    await settle(tester);
    // [가,다,나] → 가 0, 다 1, 나 2: 다·나 둘이 간다.
    expect(server.writes.map((w) => w.$1), [
      'PUT /v1/shops/3/training-options/3',
      'PUT /v1/shops/3/training-options/2',
    ]);
  });

  testWidgets('두 번째 PUT 이 실패하면 문구를 보이고 다시 읽은 차례로 그린다', (tester) async {
    final server = _server(
      activities: [
        optionJson(1, '가', position: 0),
        optionJson(2, '나', position: 0),
        optionJson(3, '다', position: 0),
      ],
    )..failWriteNumber = 2;
    await openTrainingSettings(tester, server, _path);

    await _tap(tester, _up(3));

    expect(server.writes, hasLength(2));
    expect(find.textContaining('잠시 문제가 생겼어요'), findsOneWidget);
    // 첫 PUT(다 → 1)만 반영됐다 — (position, id) 로 가·나(0) 다음 다(1).
    expect(_shown(tester, [1, 2, 3]), [1, 2, 3]);
    expect(tester.widget<Pressable>(_up(3)).onTap, isNotNull);
  });

  testWidgets('맨 위 ▲·맨 아래 ▼ 는 눌리지 않는다', (tester) async {
    await openTrainingSettings(tester, _server(), _path);

    expect(_enabled(tester, _up(1)), isFalse);
    expect(_enabled(tester, _down(1)), isTrue);
    expect(_enabled(tester, _up(3)), isTrue);
    expect(_enabled(tester, _down(3)), isFalse);
  });

  testWidgets('60개(끈 것 포함)면 항목 더하기가 눌리지 않고 까닭이 보인다', (tester) async {
    await openTrainingSettings(
      tester,
      _server(
        activities: [
          for (var i = 1; i <= 60; i++)
            optionJson(i, '항목$i', position: i, hidden: i.isEven),
        ],
      ),
      _path,
    );

    final add = find.widgetWithText(AppButton, AppStrings.trainingOptionAdd);
    await tester.scrollUntilVisible(add, 500);
    expect(tester.widget<AppButton>(add).onPressed, isNull);
    expect(find.text(AppStrings.trainingOptionLimit), findsOneWidget);
  });

  testWidgets('긴 목록 아래에서 ▲ 가 실패해도 까닭이 화면 안에 보인다', (tester) async {
    final server = _server(
      activities: [
        for (var i = 1; i <= 40; i++) optionJson(i, '항목$i', position: i),
      ],
    )..failWriteNumber = 1;
    await openTrainingSettings(tester, server, _path);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pump();

    await tester.drag(find.byType(Scrollable).first, const Offset(0, -5000));
    await tester.pumpAndSettle();
    await _tap(tester, _up(40));

    final text = find.textContaining('잠시 문제가 생겼어요');
    expect(text, findsOneWidget);
    final top = tester.getTopLeft(text).dy;
    expect(top, inInclusiveRange(0, 844));
  });

  testWidgets('직원은 스위치·▲▼·더하기가 눌리지 않고 시트가 열리지 않는다', (tester) async {
    final server = _server();
    await openTrainingSettings(tester, server, _path, role: 'staff');

    expect(find.text(AppStrings.trainingSettingsOwnerOnly), findsOneWidget);
    expect(tester.widget<AppSwitch>(_switchOf(1)).onChanged, isNull);
    expect(_enabled(tester, _down(1)), isFalse);
    final add = find.widgetWithText(AppButton, AppStrings.trainingOptionAdd);
    await tester.ensureVisible(add);
    expect(tester.widget<AppButton>(add).onPressed, isNull);
    await _tap(tester, find.descendant(of: _row(1), matching: find.text('매트')));
    expect(find.byType(TextField), findsNothing);
    expect(server.writes, isEmpty);
  });

  testWidgets('모르는 :list 경로는 교육 기록 설정 첫 화면을 보인다', (tester) async {
    await openTrainingSettings(
      tester,
      _server(),
      '/settings/training/options/nothing',
    );

    expect(find.byKey(ScreenKeys.trainingSettings), findsOneWidget);
    expect(find.byKey(ScreenKeys.trainingOptions), findsNothing);
  });
}