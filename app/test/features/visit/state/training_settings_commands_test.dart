import 'package:chagocnote/core/error/api_exception.dart';
import 'package:chagocnote/features/visit/api/record_models.dart';
import 'package:chagocnote/features/visit/api/training_models.dart';
import 'package:chagocnote/features/visit/state/report_providers.dart';
import 'package:chagocnote/features/visit/state/training_settings_commands.dart';
import 'package:chagocnote/features/visit/state/visit_providers.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/customer_test_app.dart';
import '../../../support/fake_http_client_adapter.dart';
import '../../../support/visit_fixtures.dart';
import '../../../support/visit_test_backend.dart' show bodyOf;

const _shop = customerTestShopId;

TrainingForm _form({
  List<Map<String, dynamic>>? fields,
  List<Map<String, dynamic>>? activities,
  List<Map<String, dynamic>> groomingFields = const [],
}) => TrainingForm.fromJson(
  trainingFormJson(
    fields: fields,
    activities: activities,
    groomingFields: groomingFields,
  ),
);

Map<String, dynamic> _fieldJson(
  String code, {
  String? label,
  bool hidden = false,
  bool reportVisible = false,
}) => {
  'code': code,
  'label': label ?? '기본-$code',
  'default_label': '기본-$code',
  'hidden': hidden,
  'hideable': code != 'program',
  'report_visible': reportVisible,
  'reportable': code != 'note' && code != 'next_plan',
};

const _codes = [
  'program',
  'goal',
  'activities',
  'reactions',
  'tension',
  'stopped',
  'note',
  'next_plan',
  'homework',
];

Map<String, dynamic> _optionRow(int id, String label, int position) => {
  'id': id,
  'code': null,
  'label': label,
  'position': position,
  'hidden': false,
};

/// 양식 PUT 의 응답 — 보낸 칸에 서버가 채우는 칸을 더한다(이름이 null 이면 기본 이름).
FakeResponse _fieldsEcho(Map<String, dynamic>? body) => FakeResponse(
  statusCode: 200,
  data: {
    'fields': [
      for (final f in (body!['fields'] as List).cast<Map<String, dynamic>>())
        {
          ...f,
          'label': f['label'] ?? '기본-${f['code']}',
          'default_label': '기본-${f['code']}',
          'hideable': true,
          'reportable': true,
        },
    ],
  },
);

/// 요청을 모으고 쓰기에는 [writes] 가 답하는 가짜 서버. 양식 GET 의 수를 센다.
class _Spy {
  _Spy(FakeResponse? Function(String key, Map<String, dynamic>? body) writes) {
    setup = CustomerTestSetup((options, body) {
      final key = '${options.method} ${options.path}';
      if (key == 'GET /v1/shops/3/training-form') {
        formReads++;
        return FakeResponse(statusCode: 200, data: trainingFormJson());
      }
      final json = options.method == 'DELETE' || body == null
          ? null
          : bodyOf(body);
      sent.add((key, json));
      final r = writes(key, json);
      if (r == null) fail('예상하지 못한 요청: $key');
      return r;
    });
  }

  late final CustomerTestSetup setup;
  int formReads = 0;
  final sent = <(String, Map<String, dynamic>?)>[];

  TrainingSettingsCommands get commands =>
      setup.container.read(trainingSettingsCommandsProvider);

  /// 양식 provider 를 듣고 있게 해, 무효화가 다시 읽기로 드러나게 한다.
  Future<void> watchForm() async {
    setup.container.listen(trainingFormProvider(_shop), (_, _) {});
    await setup.container.read(trainingFormProvider(_shop).future);
  }

  /// 무효화된 양식이 다시 읽히길 기다린다.
  Future<void> settle() =>
      setup.container.read(trainingFormProvider(_shop).future);
}

void main() {
  group('setField', () {
    test('아홉 칸을 통째로 보내고 바꾼 칸만 다르다 — 이름은 바꾼 것만 싣고 나머지는 null', () async {
      final spy = _Spy(
        (key, body) => key == 'PUT /v1/shops/3/training-form/fields'
            ? _fieldsEcho(body)
            : null,
      );
      addTearDown(spy.setup.container.dispose);
      final form = _form(
        fields: [
          for (final c in _codes)
            _fieldJson(
              c,
              label: c == 'goal' ? '바꾼 이름' : null,
              reportVisible: c == 'homework',
            ),
        ],
      );

      await spy.commands.setField(_shop, form, 'stopped', hidden: true);

      final fields = (spy.sent.single.$2!['fields'] as List)
          .cast<Map<String, dynamic>>();
      expect(fields.map((f) => f['code']), _codes);
      for (final f in fields) {
        expect(f.keys.toSet(), {'code', 'label', 'hidden', 'report_visible'});
        expect(f['hidden'], f['code'] == 'stopped');
        expect(f['report_visible'], f['code'] == 'homework');
        expect(f['label'], f['code'] == 'goal' ? '바꾼 이름' : isNull);
      }
    });

    test('resetLabel 이면 그 칸의 이름은 null', () async {
      final spy = _Spy(
        (key, body) => _fieldsEcho(body),
      );
      addTearDown(spy.setup.container.dispose);
      final form = _form(
        fields: [
          for (final c in _codes) _fieldJson(c, label: '바꾼 $c'),
        ],
      );

      await spy.commands.setField(_shop, form, 'goal', resetLabel: true);

      final fields = (spy.sent.single.$2!['fields'] as List)
          .cast<Map<String, dynamic>>();
      expect(fields.firstWhere((f) => f['code'] == 'goal')['label'], isNull);
      expect(
        fields.firstWhere((f) => f['code'] == 'stopped')['label'],
        '바꾼 stopped',
      );
    });

    test('label 을 주면 그 칸의 이름이 바뀌고, 기본 이름과 같으면 null', () async {
      final spy = _Spy(
        (key, body) => _fieldsEcho(body),
      );
      addTearDown(spy.setup.container.dispose);
      final form = _form();

      await spy.commands.setField(_shop, form, 'goal', label: '새 이름');
      await spy.commands.setField(_shop, form, 'goal', label: '오늘의 목표');

      List<Map<String, dynamic>> fieldsOf(int i) =>
          (spy.sent[i].$2!['fields'] as List).cast<Map<String, dynamic>>();
      expect(fieldsOf(0).firstWhere((f) => f['code'] == 'goal')['label'], '새 이름');
      expect(fieldsOf(1).firstWhere((f) => f['code'] == 'goal')['label'], isNull);
    });

    test('실패해도 양식을 다시 읽는다', () async {
      final spy = _Spy(
        (key, body) => const FakeResponse(
          statusCode: 422,
          data: {'code': 'VALIDATION_ERROR', 'message': 'x'},
        ),
      );
      addTearDown(spy.setup.container.dispose);
      await spy.watchForm();

      await expectLater(
        spy.commands.setField(_shop, _form(), 'goal', hidden: true),
        throwsA(isA<ApiException>()),
      );
      await spy.settle();

      expect(spy.formReads, 2);
    });
  });

  group('알림장 미리보기', () {
    test('설정을 쓰면 성공하든 실패하든 미리보기를 다시 읽게 비운다', () async {
      var previewReads = 0;
      final spy = _Spy((key, body) {
        if (key == 'GET /v1/shops/3/visits/9/report') {
          previewReads++;
          return const FakeResponse(
            statusCode: 409,
            data: {'code': 'VISIT_NO_RECORD_YET', 'message': 'x'},
          );
        }
        if (key == 'PUT /v1/shops/3/training-form/fields') {
          return _fieldsEcho(body);
        }
        return const FakeResponse(
          statusCode: 500,
          data: {'code': 'X', 'message': 'x'},
        );
      });
      addTearDown(spy.setup.container.dispose);
      final c = spy.setup.container;
      const key = (shopId: _shop, visitId: 9);
      Future<void> reload() =>
          c.read(visitReportProvider(key).future).then((_) {}, onError: (_) {});
      c.listen(visitReportProvider(key), (_, _) {});
      await reload();
      expect(previewReads, 1);

      await spy.commands.setField(_shop, _form(), 'goal', hidden: true);
      await reload();
      expect(previewReads, 2);

      await expectLater(
        spy.commands.removeOption(_shop, 5),
        throwsA(isA<ApiException>()),
      );
      await reload();
      expect(previewReads, 3);
    });
  });

  group('setOption', () {
    test('지금 position 을 그대로 싣는다', () async {
      final spy = _Spy(
        (key, body) => FakeResponse(
          statusCode: 200,
          data: {'id': 2, 'code': null, ...body!},
        ),
      );
      addTearDown(spy.setup.container.dispose);
      final option = TrainingOption.fromJson(_optionRow(2, '욕조', 7));

      await spy.commands.setOption(_shop, option, hidden: true);

      expect(spy.sent.single.$1, 'PUT /v1/shops/3/training-options/2');
      expect(spy.sent.single.$2, {
        'label': '욕조',
        'position': 7,
        'hidden': true,
      });
    });
  });

  group('moveOption', () {
    List<TrainingOption> three() => [
      TrainingOption.fromJson(_optionRow(1, '가', 0)),
      TrainingOption.fromJson(_optionRow(2, '나', 0)),
      TrainingOption.fromJson(_optionRow(3, '다', 1)),
    ];

    test('같은 위치의 둘을 바꾸면 renumbered 의 차례·값으로 PUT 한다', () async {
      final spy = _Spy(
        (key, body) => FakeResponse(
          statusCode: 200,
          data: {'id': 0, 'code': null, ...body!},
        ),
      );
      addTearDown(spy.setup.container.dispose);

      await spy.commands.moveOption(_shop, three(), 1, up: true);

      expect(spy.sent.map((e) => e.$1), [
        'PUT /v1/shops/3/training-options/1',
        'PUT /v1/shops/3/training-options/3',
      ]);
      expect(spy.sent[0].$2!['position'], 1);
      expect(spy.sent[0].$2!['label'], '가');
      expect(spy.sent[1].$2!['position'], 2);
    });

    test('두 번째 PUT 이 500 이면 세 번째는 나가지 않고 던지며 양식을 다시 읽는다', () async {
      var puts = 0;
      final spy = _Spy((key, body) {
        puts++;
        if (puts == 2) {
          return const FakeResponse(
            statusCode: 500,
            data: {'code': 'INTERNAL', 'message': 'x'},
          );
        }
        return FakeResponse(
          statusCode: 200,
          data: {'id': 0, 'code': null, ...body!},
        );
      });
      addTearDown(spy.setup.container.dispose);
      await spy.watchForm();
      // 위치 [0,1,2] 에서 맨 끝을 올리면 둘, 여기서는 셋이 바뀌게 맨 위를 내린다.
      final list = [
        TrainingOption.fromJson(_optionRow(1, '가', 0)),
        TrainingOption.fromJson(_optionRow(2, '나', 1)),
        TrainingOption.fromJson(_optionRow(3, '다', 5)),
      ];

      await expectLater(
        spy.commands.moveOption(_shop, list, 0, up: false),
        throwsA(isA<ApiException>()),
      );
      await spy.settle();

      // 나, 가 가 새 차례 → 나 0, 가 1, 다 2(5→2). 첫 둘만 시도되고 셋째는 없다.
      expect(spy.sent, hasLength(2));
      expect(spy.formReads, 2);
    });

    test('옮길 것이 없으면 아무것도 보내지 않는다', () async {
      final spy = _Spy((key, body) => null);
      addTearDown(spy.setup.container.dispose);

      await spy.commands.moveOption(_shop, three(), 0, up: true);

      expect(spy.sent, isEmpty);
    });
  });

  group('removeOption', () {
    test('실패해도 양식을 다시 읽는다', () async {
      final spy = _Spy(
        (key, body) => const FakeResponse(
          statusCode: 409,
          data: {'code': 'X', 'message': 'x'},
        ),
      );
      addTearDown(spy.setup.container.dispose);
      await spy.watchForm();

      await expectLater(
        spy.commands.removeOption(_shop, 2),
        throwsA(isA<ApiException>()),
      );
      await spy.settle();

      expect(spy.sent.single.$1, 'DELETE /v1/shops/3/training-options/2');
      expect(spy.formReads, 2);
    });
  });

  group('매장 칸', () {
    RecordField field({
      String? unit = '분',
      bool reportVisible = false,
      int position = 4,
    }) => RecordField.tryParse(
      recordFieldJson(
        id: 7,
        label: '털 길이',
        unit: unit,
        reportVisible: reportVisible,
        position: position,
      ),
    )!;

    test('setRecordField(reportVisible) 는 나머지를 지금 값으로 싣는다', () async {
      final spy = _Spy(
        (key, body) => FakeResponse(
          statusCode: 200,
          data: {'id': 7, 'kind': 'number', ...body!},
        ),
      );
      addTearDown(spy.setup.container.dispose);

      await spy.commands.setRecordField(_shop, field(), reportVisible: true);

      expect(spy.sent.single.$1, 'PUT /v1/shops/3/record-fields/7');
      expect(spy.sent.single.$2, {
        'label': '털 길이',
        'unit': '분',
        'report_visible': true,
        'position': 4,
      });
    });

    test('clearUnit 이면 단위가 null', () async {
      final spy = _Spy(
        (key, body) => FakeResponse(
          statusCode: 200,
          data: {'id': 7, 'kind': 'number', ...body!},
        ),
      );
      addTearDown(spy.setup.container.dispose);

      await spy.commands.setRecordField(_shop, field(), clearUnit: true);

      expect(spy.sent.single.$2!['unit'], isNull);
    });

    test('addRecordField 는 본문을 서버 글자로 보내고 만든 칸을 돌려준다', () async {
      final spy = _Spy(
        (key, body) => FakeResponse(
          statusCode: 201,
          data: {'id': 9, 'position': 0, ...body!, 'kind': body['kind']},
        ),
      );
      addTearDown(spy.setup.container.dispose);

      final made = await spy.commands.addRecordField(
        _shop,
        section: FieldSection.training,
        kind: FieldKind.number,
        label: '횟수',
        unit: '회',
      );

      expect(spy.sent.single.$1, 'POST /v1/shops/3/record-fields');
      expect(spy.sent.single.$2, {
        'section': 'training',
        'kind': 'number',
        'label': '횟수',
        'unit': '회',
        'report_visible': false,
      });
      expect(made.id, 9);
      expect(made.kind, FieldKind.number);
    });

    test('moveRecordField 는 값이 바뀌는 것만 차례로 PUT 한다', () async {
      final spy = _Spy(
        (key, body) => FakeResponse(
          statusCode: 200,
          data: {'id': 0, 'kind': 'text', ...body!},
        ),
      );
      addTearDown(spy.setup.container.dispose);
      final list = [
        RecordField.tryParse(recordFieldJson(id: 1, position: 0))!,
        RecordField.tryParse(recordFieldJson(id: 2, position: 1))!,
      ];

      await spy.commands.moveRecordField(_shop, list, 1, up: true);

      expect(spy.sent.map((e) => e.$1), [
        'PUT /v1/shops/3/record-fields/2',
        'PUT /v1/shops/3/record-fields/1',
      ]);
      expect(spy.sent[0].$2!['position'], 0);
      expect(spy.sent[1].$2!['position'], 1);
    });

    test('removeRecordField 는 DELETE 하고 양식을 다시 읽는다', () async {
      final spy = _Spy((key, body) => const FakeResponse(statusCode: 204));
      addTearDown(spy.setup.container.dispose);
      await spy.watchForm();

      await spy.commands.removeRecordField(_shop, 7);
      await spy.settle();

      expect(spy.sent.single.$1, 'DELETE /v1/shops/3/record-fields/7');
      expect(spy.formReads, 2);
    });
  });
}
