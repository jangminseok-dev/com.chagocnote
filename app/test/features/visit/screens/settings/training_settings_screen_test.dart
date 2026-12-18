import 'package:chagocnote/core/router/app_router.dart';
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/design/widgets/app_button.dart';
import 'package:chagocnote/design/widgets/app_switch.dart';
import 'package:chagocnote/features/visit/state/visit_providers.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/customer_test_app.dart';
import '../../../../support/fake_http_client_adapter.dart';
import '../../../../support/visit_fixtures.dart';
import '../../../../support/visit_test_backend.dart';
import '../../../../support/scale_shots.dart';

const _formPath = '/v1/shops/3/training-form';

/// 양식 서버. 기본 칸 PUT 은 받은 아홉 칸을 [puts] 에 적어 양식에 반영한다.
class _Server {
  _Server({
    List<Map<String, dynamic>>? fields,
    List<Map<String, dynamic>>? activities,
    List<Map<String, dynamic>>? situations,
    List<Map<String, dynamic>> grooming = const [],
    List<Map<String, dynamic>> training = const [],
  }) {
    form = trainingFormJson(
      fields: fields,
      activities: activities,
      situations: situations,
      groomingFields: grooming,
      trainingFields: training,
    );
  }

  late Map<String, dynamic> form;
  FakeResponse? getError;
  FakeResponse? putError;
  final puts = <Map<String, dynamic>>[];

  late final backend = VisitTestBackend({
    'GET $_formPath': (o, b) =>
        getError ?? FakeResponse(statusCode: 200, data: form),
    'PUT $_formPath/fields': (o, body) {
      final sent = bodyOf(body);
      puts.add(sent);
      if (putError case final e?) return e;
      final old = {
        for (final f in (form['fields'] as List).cast<Map<String, dynamic>>())
          f['code'] as String: f,
      };
      form = {
        ...form,
        'fields': [
          for (final f in (sent['fields'] as List).cast<Map<String, dynamic>>())
            {
              ...old[f['code']]!,
              'label': f['label'] ?? old[f['code']]!['default_label'],
              'hidden': f['hidden'],
              'report_visible': f['report_visible'],
            },
        ],
      };
      return FakeResponse(statusCode: 200, data: {'fields': form['fields']});
    },
    'GET /v1/shops/3/report-settings': (o, b) =>
        FakeResponse(statusCode: 200, data: reportSettingsJson()),
  });
}

List<Map<String, dynamic>> _fields({
  Map<String, Map<String, dynamic>> change = const {},
}) {
  final base = (trainingFormJson()['fields'] as List)
      .cast<Map<String, dynamic>>();
  return [
    for (final f in base) {...f, ...?change[f['code']]},
  ];
}

Future<CustomerTestSetup> _open(
  WidgetTester tester,
  _Server server, {
  String role = 'owner',
}) async {
  final setup = CustomerTestSetup(server.backend.call, role: role);
  addTearDown(setup.container.dispose);
  useTallView(tester, height: 1500);
  await pushOnHome<Object?>(tester, setup, '/settings/training');
  return setup;
}

Finder _switch(String label) =>
    find.byWidgetPredicate((w) => w is AppSwitch && w.semanticLabel == label);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await settle(tester);
}

Map<String, dynamic> _sentField(_Server server, String code) =>
    (server.puts.last['fields'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((f) => f['code'] == code);

/// 쌓아 연 맨 위 화면의 경로.
String _location(CustomerTestSetup setup) => setup.container
    .read(routerProvider)
    .routerDelegate
    .currentConfiguration
    .last
    .matchedLocation;

void main() {
  testWidgets('기본 칸 아홉 줄이 서버 차례이고 program 줄에는 스위치가 없다', (tester) async {
    await _open(tester, _Server());

    expect(find.byKey(ScreenKeys.trainingSettings), findsOneWidget);
    expect(find.text(AppStrings.trainingFieldsSection), findsOneWidget);
    expect(find.textContaining('이름을 누르면'), findsOneWidget);
    final names = [
      '프로그램',
      '오늘의 목표',
      '오늘 한 교육',
      '상황별 긴장 정도',
      '긴장 정도',
      '멈춤',
      '교육 메모',
      '다음에 할 것',
      '집에서 해 볼 것',
    ];
    final tops = [
      for (final n in names) tester.getTopLeft(find.text(n).first).dy,
    ];
    expect([...tops]..sort(), tops);
    expect(_switch('프로그램'), findsNothing);
    for (final n in names.skip(1)) {
      expect(_switch(n), findsOneWidget);
    }
    expect(find.text(AppStrings.trainingSettingsOwnerOnly), findsNothing);
  });

  testWidgets('바꾼 이름의 줄 아래에 기본 이름이 보인다', (tester) async {
    await _open(
      tester,
      _Server(fields: _fields(change: {'goal': {'label': '이번 목표'}})),
    );

    expect(find.text('이번 목표'), findsOneWidget);
    expect(find.text(AppStrings.trainingFieldDefaultName('오늘의 목표')), findsOneWidget);
    expect(find.textContaining('기본 이름 '), findsOneWidget);
  });

  testWidgets('스위치를 끄면 아홉 칸을 보내고 그 칸만 hidden 이다', (tester) async {
    final server = _Server(
      fields: _fields(change: {'goal': {'label': '이번 목표', 'report_visible': true}}),
    );
    await _open(tester, server);

    await _tap(tester, _switch('오늘 한 교육'));

    final sent = (server.puts.single['fields'] as List)
        .cast<Map<String, dynamic>>();
    expect(sent, hasLength(9));
    for (final f in sent) {
      expect(f['hidden'], f['code'] == 'activities');
    }
    expect(_sentField(server, 'goal')['label'], '이번 목표');
    expect(_sentField(server, 'goal')['report_visible'], isTrue);
    expect(tester.widget<AppSwitch>(_switch('오늘 한 교육')).value, isFalse);
  });

  testWidgets('줄을 눌러 이름을 바꾸면 그 칸만 그 이름이고, 빈 이름은 보내지 않는다', (tester) async {
    final server = _Server();
    await _open(tester, server);

    await _tap(tester, find.text('오늘의 목표'));
    expect(find.text(AppStrings.trainingFieldNameTitle), findsOneWidget);
    // 기본 이름 그대로면 되돌리기가 없다.
    expect(find.text(AppStrings.trainingFieldNameReset), findsNothing);

    await tester.enterText(find.byType(TextField), '   ');
    await _tap(tester, find.widgetWithText(AppButton, AppStrings.save));
    expect(find.text(AppStrings.settingNameEmpty), findsOneWidget);
    expect(server.puts, isEmpty);

    await tester.enterText(find.byType(TextField), ' 오늘 할 것 ');
    await _tap(tester, find.widgetWithText(AppButton, AppStrings.save));
    expect(server.puts, hasLength(1));
    expect(_sentField(server, 'goal')['label'], '오늘 할 것');
    for (final f in (server.puts.single['fields'] as List).cast<Map<String, dynamic>>()) {
      if (f['code'] != 'goal') expect(f['label'], isNull);
    }
    expect(find.text('오늘 할 것'), findsOneWidget);
  });

  testWidgets('시트를 연 사이 양식이 다시 읽혔으면 저장은 그때의 양식으로 보낸다', (tester) async {
    final server = _Server();
    final setup = await _open(tester, server);

    await _tap(tester, find.text('오늘의 목표'));
    // 시트가 열려 있는 동안 다른 기기가 다른 칸을 끄고, 양식이 다시 읽힌다.
    server.form = {
      ...server.form,
      'fields': [
        for (final f in (server.form['fields'] as List).cast<Map<String, dynamic>>())
          {...f, 'hidden': f['code'] == 'activities'},
      ],
    };
    setup.container.invalidate(trainingFormProvider(3));
    await settle(tester);

    await tester.enterText(find.byType(TextField), '새 목표');
    await _tap(tester, find.widgetWithText(AppButton, AppStrings.save));

    expect(server.puts, hasLength(1));
    expect(_sentField(server, 'goal')['label'], '새 목표');
    expect(_sentField(server, 'activities')['hidden'], isTrue);
  });

  testWidgets('기본 이름과 같은 이름은 null 로 보낸다', (tester) async {
    final server = _Server();
    await _open(tester, server);

    await _tap(tester, find.text('멈춤'));
    await tester.enterText(find.byType(TextField), '멈춤');
    await _tap(tester, find.widgetWithText(AppButton, AppStrings.save));

    expect(_sentField(server, 'stopped')['label'], isNull);
  });

  testWidgets('바꾼 칸의 시트에서 기본 이름으로를 누르면 그 칸이 null 이다', (tester) async {
    final server = _Server(
      fields: _fields(change: {
        'goal': {'label': '이번 목표'},
        'homework': {'label': '숙제'},
      }),
    );
    await _open(tester, server);

    await _tap(tester, find.text('이번 목표'));
    await _tap(tester, find.text(AppStrings.trainingFieldNameReset));

    expect(_sentField(server, 'goal')['label'], isNull);
    expect(_sentField(server, 'homework')['label'], '숙제');
    expect(find.text('오늘의 목표'), findsOneWidget);
  });

  testWidgets('긴장 정도 단계를 누르면 여섯 단계와 바꿀 수 없다는 한 줄이 보인다', (tester) async {
    await _open(tester, _Server());

    await _tap(tester, find.text(AppStrings.trainingLevelsRow));

    for (var i = 0; i < 6; i++) {
      expect(find.text('$i'), findsOneWidget);
    }
    expect(find.text('편안함'), findsOneWidget);
    expect(find.text('공격의 뜻'), findsOneWidget);
    expect(find.text(AppStrings.trainingLevelsFixed), findsOneWidget);
  });

  testWidgets('목록·매장 칸의 수는 끈 것을 넣고 누르면 각 경로로 간다', (tester) async {
    final setup = await _open(
      tester,
      _Server(
        activities: [
          for (var i = 1; i <= 4; i++)
            {'id': i, 'code': null, 'label': '일$i', 'position': i, 'hidden': i == 2},
        ],
        grooming: [recordFieldJson(id: 7), recordFieldJson(id: 8, label: '결')],
        training: [recordFieldJson(id: 9, label: '교')],
      ),
    );

    expect(find.text(AppStrings.trainingCountLine(AppStrings.trainingListActivity, 4)), findsOneWidget);
    expect(find.text(AppStrings.trainingCountLine(AppStrings.trainingListSituation, 3)), findsOneWidget);
    expect(find.text(AppStrings.recordFieldsCountLine(AppStrings.recordFieldsGrooming, 2)), findsOneWidget);
    expect(find.text(AppStrings.recordFieldsCountLine(AppStrings.recordFieldsTraining, 1)), findsOneWidget);

    for (final (text, path) in [
      (AppStrings.trainingCountLine(AppStrings.trainingListActivity, 4), '/settings/training/options/activity'),
      (AppStrings.trainingCountLine(AppStrings.trainingListSituation, 3), '/settings/training/options/situation'),
      (AppStrings.recordFieldsCountLine(AppStrings.recordFieldsGrooming, 2), '/settings/training/fields/grooming'),
      (AppStrings.recordFieldsCountLine(AppStrings.recordFieldsTraining, 1), '/settings/training/fields/training'),
      (AppStrings.trainingReportLinkRow, '/settings/report'),
    ]) {
      await _tap(tester, find.text(text));
      expect(_location(setup), path);
      setup.container.read(routerProvider).pop();
      await settle(tester);
      expect(_location(setup), '/settings/training');
    }
  });

  testWidgets('직원은 안내가 맨 위에 있고 스위치·이름 시트가 열리지 않지만 목록 줄은 들어간다', (tester) async {
    final server = _Server();
    final setup = await _open(tester, server, role: 'staff');

    expect(find.text(AppStrings.trainingSettingsOwnerOnly), findsOneWidget);
    expect(tester.widget<AppSwitch>(_switch('멈춤')).onChanged, isNull);
    await _tap(tester, _switch('멈춤'));
    await _tap(tester, find.text('멈춤'));
    expect(find.text(AppStrings.trainingFieldNameTitle), findsNothing);
    expect(server.puts, isEmpty);

    await _tap(
      tester,
      find.text(AppStrings.trainingCountLine(AppStrings.trainingListSituation, 3)),
    );
    expect(_location(setup), '/settings/training/options/situation');
  });

  testWidgets('양식을 읽지 못하면 처음 실패 화면이고 다시 시도하면 읽는다', (tester) async {
    final server = _Server()
      ..getError = const FakeResponse(statusCode: 503, data: 'x');
    await _open(tester, server);

    final retry = find.widgetWithText(AppButton, AppStrings.retry);
    expect(retry, findsOneWidget);
    expect(find.text(AppStrings.trainingFieldsSection), findsNothing);

    server.getError = null;
    await _tap(tester, retry);
    expect(find.text(AppStrings.trainingFieldsSection), findsOneWidget);
  });

  testWidgets('보내지 못한 문구는 굴러가지 않는 머리 아래에 있다', (tester) async {
    final server = _Server()
      ..putError = const FakeResponse(
        statusCode: 403,
        data: {'code': 'PERMISSION_DENIED', 'message': 'x'},
      );
    await _open(tester, server);

    await _tap(tester, _switch('멈춤'));

    final notice = find.text('이 작업을 할 권한이 없어요.');
    expect(notice, findsOneWidget);
    expect(find.ancestor(of: notice, matching: find.byType(Scrollable)), findsNothing);
  });

  testWidgets('기본 칸 줄의 누를 자리는 44 이상이다', (tester) async {
    await _open(tester, _Server());

    for (final code in ['program', 'stopped']) {
      expect(
        tester.getSize(find.byKey(ValueKey('training-field-$code'))).height,
        greaterThanOrEqualTo(44),
      );
    }
  });

  testWidgets('골든 — 이름 하나를 바꾸고 칸 하나를 끈 양식', (tester) async {
    await _open(
      tester,
      _Server(
        fields: _fields(change: {
          'goal': {'label': '이번 목표'},
          'stopped': {'hidden': true},
        }),
        grooming: [recordFieldJson()],
      ),
    );

    await expectLater(
      find.byKey(ScreenKeys.trainingSettings),
      matchesGoldenFile('goldens/training_settings_screen.png'),
    );
  });

  // 좁은 폰과 큰 글자에서 넘치지 않는지(그림은 tool/shoot_text_scales.sh — test/support/scale_shots.dart).
  layoutShots('value-training-settings', ScreenKeys.trainingSettings, height: 1500, (tester) async {
    await _open(
      tester,
      _Server(
        fields: _fields(change: {
          'goal': {'label': '이번 목표'},
          'stopped': {'hidden': true},
        }),
        grooming: [recordFieldJson()],
      ),
    );
  });
}
