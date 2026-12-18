import 'dart:async';

import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/design/widgets/app_button.dart';
import 'package:chagocnote/design/widgets/app_choice_chip.dart';
import 'package:chagocnote/design/widgets/app_switch.dart';
import 'package:chagocnote/design/widgets/pressable.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/training_settings_server.dart';
import '../../../../support/visit_fixtures.dart';
import '../../../../support/visit_test_backend.dart';
import '../../../../support/scale_shots.dart';

const _path = '/settings/training/fields/grooming';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await settle(tester);
}

Finder _row(int id) => find.byKey(ValueKey('record-field-$id'));
Finder _up(int id) => find.byKey(ValueKey('move-up-$id'));
Finder _down(int id) => find.byKey(ValueKey('move-down-$id'));
Finder _name(int id, String label) =>
    find.descendant(of: _row(id), matching: find.text(label));
Finder _save() => find.widgetWithText(AppButton, AppStrings.save);

List<int> _shown(WidgetTester tester, Iterable<int> ids) {
  final tops = {for (final id in ids) id: tester.getTopLeft(_row(id)).dy};
  return (tops.keys.toList()..sort((a, b) => tops[a]!.compareTo(tops[b]!)));
}

bool _enabled(WidgetTester tester, Finder f) =>
    tester.widget<Pressable>(f).onTap != null;

TrainingSettingsServer _server({List<Map<String, dynamic>>? grooming}) =>
    TrainingSettingsServer(
      grooming:
          grooming ??
          [
            recordFieldJson(id: 7, label: '털 길이', kind: 'number', unit: 'mm', position: 1),
            recordFieldJson(id: 8, label: '메모', kind: 'text', reportVisible: true, position: 2),
            recordFieldJson(id: 9, label: '확인', kind: 'check', position: 3),
          ],
    );

void main() {
  testWidgets('줄은 이름과 한 줄 설명이고 position·id 차례다', (tester) async {
    await openTrainingSettings(
      tester,
      _server(
        grooming: [
          recordFieldJson(id: 9, label: '다', kind: 'check', position: 2),
          recordFieldJson(id: 7, label: '가', kind: 'number', unit: 'mm', position: 1),
          recordFieldJson(id: 8, label: '나', kind: 'text', reportVisible: true, position: 2),
        ],
      ),
      _path,
    );

    expect(find.byKey(ScreenKeys.recordFields), findsOneWidget);
    expect(find.text(AppStrings.recordFieldsGrooming), findsOneWidget);
    expect(_shown(tester, [7, 8, 9]), [7, 8, 9]);
    expect(
      find.text(AppStrings.recordFieldMeta('number', unit: 'mm')),
      findsOneWidget,
    );
    expect(find.text(AppStrings.recordFieldMeta('text')), findsOneWidget);
    // 알림장에 나가는 칸만 그 아랫줄에 따로 적는다.
    expect(find.text(AppStrings.recordFieldReportShown), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(AppStrings.recordFieldReportShown)).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(find.text(AppStrings.recordFieldMeta('text'))).dy),
    );
  });

  testWidgets('칸 더하기 — 종류 칩·이름·수일 때만 단위·알림장에 보이기 기본 꺼짐 → POST 본문', (tester) async {
    final server = _server();
    await openTrainingSettings(tester, server, _path);

    await _tap(tester, find.widgetWithText(AppButton, AppStrings.recordFieldAdd));
    expect(find.byType(AppChoiceChip), findsNWidgets(3));
    expect(find.text(AppStrings.recordFieldKindFixed), findsOneWidget);
    expect(find.text(AppStrings.recordFieldUnit), findsNothing);
    expect(
      tester.widget<AppSwitch>(find.byType(AppSwitch)).value,
      isFalse,
    );

    await _tap(tester, find.widgetWithText(AppChoiceChip, AppStrings.recordFieldKindNumber));
    expect(find.text(AppStrings.recordFieldUnit), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, ' 목욕 시간 ');
    await tester.enterText(find.byType(TextField).last, ' 분 ');
    await _tap(tester, find.byType(AppSwitch));
    await _tap(tester, _save());

    expect(server.writes.single.$1, 'POST /v1/shops/3/record-fields');
    expect(server.writes.single.$2, {
      'section': 'grooming',
      'kind': 'number',
      'label': '목욕 시간',
      'unit': '분',
      'report_visible': true,
    });
    expect(find.text('목욕 시간'), findsOneWidget);
  });

  testWidgets('글 칸은 단위 칸이 없고 unit 이 null 이다', (tester) async {
    final server = _server();
    await openTrainingSettings(tester, server, _path);

    await _tap(tester, find.widgetWithText(AppButton, AppStrings.recordFieldAdd));
    await tester.enterText(find.byType(TextField), '특이점');
    await _tap(tester, _save());

    expect(server.writes.single.$2, {
      'section': 'grooming',
      'kind': 'text',
      'label': '특이점',
      'unit': null,
      'report_visible': false,
    });
  });

  testWidgets('단위 11자는 시트에 문구가 남고 보내지 않는다', (tester) async {
    final server = _server();
    await openTrainingSettings(tester, server, _path);

    await _tap(tester, find.widgetWithText(AppButton, AppStrings.recordFieldAdd));
    await _tap(tester, find.widgetWithText(AppChoiceChip, AppStrings.recordFieldKindNumber));
    await tester.enterText(find.byType(TextField).first, '길이');
    await tester.enterText(find.byType(TextField).last, '가나다라마바사아자차카');
    await _tap(tester, _save());

    expect(find.text(AppStrings.fieldUnitTooLong), findsOneWidget);
    expect(server.writes, isEmpty);
  });

  testWidgets('줄을 누르면 고치기 시트 — 종류는 글로만 보이고 PUT 은 바뀐 칸과 지금 position', (tester) async {
    final server = _server();
    await openTrainingSettings(tester, server, _path);

    expect(find.text(AppStrings.trainingRecordFieldsHint), findsOneWidget);
    await _tap(tester, _name(7, '털 길이'));
    expect(find.text(AppStrings.recordFieldEdit), findsOneWidget);
    expect(find.byType(AppChoiceChip), findsNothing);
    expect(find.text(AppStrings.recordFieldKindNumber), findsOneWidget);
    expect(find.text(AppStrings.recordFieldKindFixed), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '털 길이(전)');
    await tester.enterText(find.byType(TextField).last, '');
    await _tap(tester, find.byType(AppSwitch));
    await _tap(tester, _save());

    expect(server.putsOf('/record-fields/7'), [
      {'label': '털 길이(전)', 'unit': null, 'report_visible': true, 'position': 1},
    ]);
  });

  testWidgets('아이폰 SE 에서 키보드가 올라와도 고치기 시트가 넘치지 않고 지우기에 굴려 닿는다', (tester) async {
    final server = _server();
    await openTrainingSettings(tester, server, _path);

    await _tap(tester, _name(7, '털 길이'));
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1.0;
    tester.view.viewInsets = const FakeViewPadding(bottom: 291);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final remove = find.widgetWithText(AppButton, AppStrings.programDelete);
    await tester.ensureVisible(remove);
    await tester.pumpAndSettle();
    expect(tester.getRect(remove).bottom, lessThanOrEqualTo(667 - 291));
    await tester.tap(remove);
    await settle(tester);
    expect(find.text(AppStrings.recordFieldRemoveConfirm), findsOneWidget);
  });

  testWidgets('글 칸을 고치면 unit 은 null 로 간다', (tester) async {
    final server = _server();
    await openTrainingSettings(tester, server, _path);

    await _tap(tester, _name(8, '메모'));
    expect(find.text(AppStrings.recordFieldUnit), findsNothing);
    await _tap(tester, _save());

    expect(server.putsOf('/record-fields/8').single['unit'], isNull);
    expect(server.putsOf('/record-fields/8').single['position'], 2);
  });

  testWidgets('지우기 → 한 번 묻고 DELETE', (tester) async {
    final server = _server();
    await openTrainingSettings(tester, server, _path);

    await _tap(tester, _name(9, '확인'));
    await _tap(tester, find.widgetWithText(AppButton, AppStrings.programDelete));
    expect(find.text(AppStrings.recordFieldRemoveConfirm), findsOneWidget);
    expect(server.writes, isEmpty);
    await _tap(tester, find.widgetWithText(AppButton, AppStrings.programDelete));

    expect(server.writes.map((w) => w.$1), ['DELETE /v1/shops/3/record-fields/9']);
    expect(_row(9), findsNothing);
  });

  testWidgets('같은 position 인 둘에서 아래 것의 ▲ 는 renumbered 대로 보내고 순서가 바뀐다', (tester) async {
    final server = _server(
      grooming: [
        recordFieldJson(id: 1, label: '가', kind: 'text', position: 1),
        recordFieldJson(id: 2, label: '나', kind: 'text', position: 1),
        recordFieldJson(id: 3, label: '다', kind: 'text', position: 2),
      ],
    );
    await openTrainingSettings(tester, server, _path);

    await _tap(tester, _up(2));

    expect(server.putsOf('/record-fields/'), [
      {'label': '나', 'unit': null, 'report_visible': false, 'position': 0},
    ]);
    expect(_shown(tester, [1, 2, 3]), [2, 1, 3]);
  });

  testWidgets('보내는 동안 ▲▼ 는 눌리지 않아 PUT 이 겹치지 않는다', (tester) async {
    final server = _server(
      grooming: [
        recordFieldJson(id: 1, label: '가', kind: 'text', position: 0),
        recordFieldJson(id: 2, label: '나', kind: 'text', position: 0),
        recordFieldJson(id: 3, label: '다', kind: 'text', position: 0),
      ],
    )..hold = Completer<void>();
    await openTrainingSettings(tester, server, _path);

    await tester.ensureVisible(_up(3));
    await tester.tap(_up(3));
    await tester.pump(const Duration(milliseconds: 1));
    expect(_enabled(tester, _up(3)), isFalse);
    expect(_enabled(tester, _down(1)), isFalse);
    await tester.tap(_up(2), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 1));

    expect(server.writes, hasLength(1));
    server.hold!.complete();
    await settle(tester);
    expect(server.writes, hasLength(2));
  });

  testWidgets('두 번째 PUT 이 실패하면 문구를 보이고 다시 읽은 차례로 그린다', (tester) async {
    final server = _server(
      grooming: [
        recordFieldJson(id: 1, label: '가', kind: 'text', position: 0),
        recordFieldJson(id: 2, label: '나', kind: 'text', position: 0),
        recordFieldJson(id: 3, label: '다', kind: 'text', position: 0),
      ],
    )..failWriteNumber = 2;
    await openTrainingSettings(tester, server, _path);

    await _tap(tester, _up(3));

    expect(server.writes, hasLength(2));
    expect(find.textContaining('잠시 문제가 생겼어요'), findsOneWidget);
    expect(_shown(tester, [1, 2, 3]), [1, 2, 3]);
  });

  testWidgets('맨 위 ▲·맨 아래 ▼ 는 눌리지 않는다', (tester) async {
    await openTrainingSettings(tester, _server(), _path);

    expect(_enabled(tester, _up(7)), isFalse);
    expect(_enabled(tester, _down(7)), isTrue);
    expect(_enabled(tester, _down(9)), isFalse);
  });

  testWidgets('20개면 칸 더하기가 눌리지 않고 까닭이 보인다', (tester) async {
    await openTrainingSettings(
      tester,
      _server(
        grooming: [
          for (var i = 1; i <= 20; i++)
            recordFieldJson(id: i, label: '칸$i', kind: 'text', position: i),
        ],
      ),
      _path,
    );

    final add = find.widgetWithText(AppButton, AppStrings.recordFieldAdd);
    await tester.ensureVisible(add);
    expect(tester.widget<AppButton>(add).onPressed, isNull);
    expect(find.text(AppStrings.recordFieldLimit), findsOneWidget);
  });

  testWidgets('교육 부분은 교육 부분의 칸만 보인다', (tester) async {
    final server = TrainingSettingsServer(
      grooming: [recordFieldJson(id: 1, label: '미용칸', kind: 'text')],
      training: [recordFieldJson(id: 2, label: '교육칸', kind: 'text')],
    );
    await openTrainingSettings(tester, server, '/settings/training/fields/training');

    expect(find.text(AppStrings.recordFieldsTraining), findsOneWidget);
    expect(find.text('교육칸'), findsOneWidget);
    expect(find.text('미용칸'), findsNothing);
  });

  testWidgets('긴 목록 아래에서 ▲ 가 실패해도 까닭이 화면 안에 보인다', (tester) async {
    final server = _server(
      grooming: [
        for (var i = 1; i <= 20; i++)
          recordFieldJson(id: i, label: '칸$i', kind: 'text', position: i),
      ],
    )..failWriteNumber = 1;
    await openTrainingSettings(tester, server, _path);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pump();

    await tester.drag(find.byType(Scrollable).first, const Offset(0, -5000));
    await tester.pumpAndSettle();
    await _tap(tester, _up(20));

    final text = find.textContaining('잠시 문제가 생겼어요');
    expect(text, findsOneWidget);
    final top = tester.getTopLeft(text).dy;
    expect(top, inInclusiveRange(0, 844));
  });

  testWidgets('직원은 ▲▼·더하기가 눌리지 않고 시트가 열리지 않는다', (tester) async {
    final server = _server();
    await openTrainingSettings(tester, server, _path, role: 'staff');

    expect(find.text(AppStrings.trainingSettingsOwnerOnly), findsOneWidget);
    expect(_enabled(tester, _down(7)), isFalse);
    final add = find.widgetWithText(AppButton, AppStrings.recordFieldAdd);
    await tester.ensureVisible(add);
    expect(tester.widget<AppButton>(add).onPressed, isNull);
    await _tap(tester, _name(7, '털 길이'));
    expect(find.byType(TextField), findsNothing);
    expect(server.writes, isEmpty);
  });

  testWidgets('모르는 :section 경로는 교육 기록 설정 첫 화면을 보인다', (tester) async {
    await openTrainingSettings(tester, _server(), '/settings/training/fields/nothing');

    expect(find.byKey(ScreenKeys.trainingSettings), findsOneWidget);
    expect(find.byKey(ScreenKeys.recordFields), findsNothing);
  });

  // 좁은 폰과 큰 글자에서 넘치지 않는지(그림은 tool/shoot_text_scales.sh — test/support/scale_shots.dart).
  layoutShots('value-record-fields', ScreenKeys.recordFields, height: 700, (tester) async {
    await openTrainingSettings(tester, _server(), _path);
  });
}
