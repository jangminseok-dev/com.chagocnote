import 'dart:async';

import 'package:chagocnote/design/widgets/app_button.dart';
import 'package:chagocnote/design/widgets/app_switch.dart';
import 'package:chagocnote/features/visit/screens/settings/report_training_section.dart';
import 'package:chagocnote/features/visit/state/visit_providers.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/customer_test_app.dart';
import '../../../../support/fake_http_client_adapter.dart';
import '../../../../support/visit_fixtures.dart';
import '../../../../support/visit_test_backend.dart';

const _formPath = '/v1/shops/3/training-form';

/// 양식 서버. GET 은 지금의 [form] 으로 답하고, 기본 칸 PUT 은 받은 아홉 칸을 [puts] 에 적어 양식에 반영한다.
class _Server {
  _Server({List<Map<String, dynamic>>? fields, this.grooming = const []}) {
    form = trainingFormJson(fields: fields, groomingFields: grooming);
  }

  final List<Map<String, dynamic>> grooming;
  late Map<String, dynamic> form;
  FakeResponse? getError;
  FakeResponse? putError;
  Completer<void>? getGate;
  final puts = <Map<String, dynamic>>[];
  final recordPuts = <Map<String, dynamic>>[];

  late final backend = VisitTestBackend({
    'GET /v1/shops/3/report-settings': (o, b) =>
        FakeResponse(statusCode: 200, data: reportSettingsJson()),
    'GET $_formPath': (o, b) async {
      await getGate?.future;
      return getError ?? FakeResponse(statusCode: 200, data: form);
    },
    'PUT $_formPath/fields': (o, body) async {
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
    'PUT /v1/shops/3/record-fields/7': (o, body) async {
      recordPuts.add(bodyOf(body));
      return FakeResponse(statusCode: 200, data: recordFieldJson());
    },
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
  useTallView(tester, height: 2400);
  await pushOnHome<Object?>(tester, setup, '/settings/report');
  return setup;
}

Finder _switch(String label) =>
    find.byWidgetPredicate((w) => w is AppSwitch && w.semanticLabel == label);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await settle(tester);
}

Finder get _section => find.byKey(const ValueKey('report-training-section'));

List<String> _labels(WidgetTester tester) => [
  for (final s in tester.widgetList<AppSwitch>(
    find.descendant(of: _section, matching: find.byType(AppSwitch)),
  ))
    s.semanticLabel!,
];

Finder get _retry =>
    find.byWidgetPredicate((w) => w is AppButton && w.label == AppStrings.retry);

void main() {
  testWidgets('스위치 일곱이 웹 순서이고 이름은 양식의 지금 이름이다', (tester) async {
    final server = _Server(
      fields: _fields(change: {'goal': {'label': '이번 목표'}}),
    );
    await _open(tester, server);

    expect(_labels(tester), [
      '프로그램',
      '이번 목표',
      '오늘 한 교육',
      '긴장 정도',
      '상황별 긴장 정도',
      '멈춤',
      '집에서 해 볼 것',
    ]);
    expect(find.text(AppStrings.reportTrainingInternalNote), findsOneWidget);
  });

  testWidgets('끈 칸의 스위치는 눌리지 않고 까닭이 보인다', (tester) async {
    final server = _Server(
      fields: _fields(
        change: {
          'goal': {'hidden': true, 'report_visible': true},
        },
      ),
    );
    await _open(tester, server);

    final goal = tester.widget<AppSwitch>(_switch('오늘의 목표'));
    expect(goal.value, isTrue);
    expect(goal.onChanged, isNull);
    expect(find.text(AppStrings.reportTrainingFieldHidden), findsOneWidget);
    await _tap(tester, _switch('오늘의 목표'));
    expect(server.puts, isEmpty);
  });

  testWidgets('긴장 정도를 켜면 아홉 칸을 보내고 그 칸만 알림장 값이 켜진다', (tester) async {
    final server = _Server(
      fields: _fields(change: {'goal': {'label': '이번 목표', 'report_visible': true}}),
    );
    await _open(tester, server);

    await _tap(tester, _switch('긴장 정도'));

    final sent = (server.puts.single['fields'] as List)
        .cast<Map<String, dynamic>>();
    expect(sent, hasLength(9));
    for (final f in sent) {
      expect(f['report_visible'], f['code'] == 'tension' || f['code'] == 'goal');
    }
    expect(sent.firstWhere((f) => f['code'] == 'goal')['label'], '이번 목표');
    expect(sent.firstWhere((f) => f['code'] == 'tension')['label'], isNull);
    expect(tester.widget<AppSwitch>(_switch('긴장 정도')).value, isTrue);
  });

  testWidgets('다시 읽는 중·다시 읽기 실패 동안 누른 것은 보내지 않는다', (tester) async {
    final server = _Server();
    await _open(tester, server);

    server.getGate = Completer<void>();
    // 첫 누름이 보내는 동안 다시 읽기가 붙들려 있다.
    await _tap(tester, _switch('멈춤'));
    expect(server.puts, hasLength(1));
    await _tap(tester, _switch('오늘 한 교육'));
    expect(server.puts, hasLength(1));

    server.getGate!.complete();
    server.getGate = null;
    await settle(tester);

    server.getError = const FakeResponse(statusCode: 503, data: 'x');
    await _tap(tester, _switch('멈춤'));
    expect(server.puts, hasLength(2));
    // 다시 읽기가 실패하면 낡은 값 위의 스위치는 없고 한 줄 다시 시도만 있다.
    expect(_switch('오늘 한 교육'), findsNothing);
    expect(_retry, findsOneWidget);

    server.getError = null;
    await _tap(tester, _retry);
    await _tap(tester, _switch('오늘 한 교육'));
    expect(server.puts, hasLength(3));
  });

  testWidgets('매장 칸 스위치는 지금 이름·단위·위치와 바뀐 알림장 값을 보낸다', (tester) async {
    final server = _Server(
      grooming: [
        recordFieldJson(label: '털 길이', unit: 'mm', position: 4),
      ],
    );
    await _open(tester, server);

    expect(find.text(AppStrings.recordSectionGrooming), findsOneWidget);
    await _tap(tester, _switch('털 길이'));

    expect(server.recordPuts.single, {
      'label': '털 길이',
      'unit': 'mm',
      'report_visible': true,
      'position': 4,
    });
  });

  testWidgets('직원은 스위치가 눌리지 않는다', (tester) async {
    final server = _Server();
    await _open(tester, server, role: 'staff');

    expect(tester.widget<AppSwitch>(_switch('멈춤')).onChanged, isNull);
    await _tap(tester, _switch('멈춤'));
    expect(server.puts, isEmpty);
  });

  testWidgets('양식을 읽지 못하면 구역만 한 줄 다시 시도이고 다시 읽는다', (tester) async {
    final server = _Server()
      ..getError = const FakeResponse(statusCode: 503, data: 'x');
    await _open(tester, server);

    expect(find.byType(ReportTrainingSection), findsOneWidget);
    expect(_retry, findsOneWidget);
    expect(find.text('알림장 설정'), findsOneWidget);

    server.getError = null;
    await _tap(tester, _retry);
    expect(_switch('멈춤'), findsOneWidget);
  });

  testWidgets('보호자가 받는 모습은 켠 줄만 보이고, 켠 것이 없으면 꺼져 있다고 한다', (tester) async {
    final server = _Server(
      fields: _fields(
        change: {
          'goal': {'report_visible': true},
          'homework': {'report_visible': true},
        },
      ),
    );
    await _open(tester, server);

    expect(find.text(AppStrings.reportGuardianSees), findsWidgets);
    expect(find.text(AppStrings.reportTrainingSampleGoal), findsOneWidget);
    expect(find.text(AppStrings.reportTrainingSampleHomework), findsOneWidget);
    expect(find.text(AppStrings.reportTrainingSampleStopped), findsNothing);
    expect(find.text(AppStrings.reportTrainingSampleProgram), findsNothing);
    expect(find.text(AppStrings.reportTrainingPreviewOff), findsNothing);

    await _tap(tester, _switch('오늘의 목표'));
    await _tap(tester, _switch('집에서 해 볼 것'));
    expect(find.text(AppStrings.reportTrainingSampleGoal), findsNothing);
    expect(find.text(AppStrings.reportTrainingPreviewOff), findsOneWidget);
  });

  testWidgets('보내지 못하면 구역 안에 한 줄로 까닭을 말하고 다시 읽은 값으로 그린다', (tester) async {
    final server = _Server()
      ..putError = const FakeResponse(
        statusCode: 403,
        data: {'code': 'PERMISSION_DENIED', 'message': 'x'},
      );
    await _open(tester, server);

    await _tap(tester, _switch('멈춤'));

    expect(find.text('이 작업을 할 권한이 없어요.'), findsOneWidget);
    expect(tester.widget<AppSwitch>(_switch('멈춤')).value, isFalse);
  });

  testWidgets('다시 읽기가 끝난 직후 다시 그리기 전에 눌러도 보내는 때 읽은 양식으로 보낸다', (tester) async {
    final server = _Server();
    final setup = await _open(tester, server);
    // 그려 둔 스위치의 누름 처리(= build 때 잡은 양식).
    final staleTap = tester.widget<AppSwitch>(_switch('멈춤')).onChanged!;

    // 서버에서 '오늘의 목표' 가 기록에서 꺼졌고, 양식을 다시 읽어 끝났지만 아직 다시 그리지 않았다.
    server.form = {
      ...server.form,
      'fields': _fields(change: {'goal': {'hidden': true}}),
    };
    setup.container.invalidate(trainingFormProvider(3));
    await tester.runAsync(
      () => setup.container.read(trainingFormProvider(3).future),
    );

    staleTap(true);
    await settle(tester);

    final sent = (server.puts.single['fields'] as List)
        .cast<Map<String, dynamic>>();
    expect(sent.firstWhere((f) => f['code'] == 'goal')['hidden'], isTrue);
    expect(sent.firstWhere((f) => f['code'] == 'stopped')['report_visible'], isTrue);
  });
}
