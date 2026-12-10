import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'package:chagocnote/core/router/app_router.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_app.dart';
import 'fake_http_client_adapter.dart';
import 'visit_fixtures.dart';
import 'visit_test_backend.dart';

/// 고르는 목록·매장 칸 설정 화면 테스트의 상태를 가진 가짜 서버. 쓰기는 양식에 반영하고 [writes] 에 남긴다
/// (`METHOD 경로` 와 본문).
class TrainingSettingsServer {
  TrainingSettingsServer({
    List<Map<String, dynamic>>? activities,
    List<Map<String, dynamic>>? situations,
    List<Map<String, dynamic>> grooming = const [],
    List<Map<String, dynamic>> training = const [],
  }) {
    form = trainingFormJson(
      activities: activities,
      situations: situations,
      groomingFields: grooming,
      trainingFields: training,
    );
  }

  late Map<String, dynamic> form;
  final writes = <(String, Map<String, dynamic>?)>[];

  /// 몇 번째 쓰기(1부터)를 실패시킬지.
  int? failWriteNumber;

  /// 있으면 쓰기가 이 신호를 기다린다.
  Completer<void>? hold;

  int _nextId = 500;

  Iterable<Map<String, dynamic>> get _allOptions sync* {
    final options = form['options'] as Map<String, dynamic>;
    for (final list in options.values) {
      yield* (list as List).cast<Map<String, dynamic>>();
    }
  }

  Iterable<Map<String, dynamic>> get _allFields sync* {
    final fields = form['record_fields'] as Map<String, dynamic>;
    for (final list in fields.values) {
      yield* (list as List).cast<Map<String, dynamic>>();
    }
  }

  List<Map<String, dynamic>> putsOf(String pathPart) => [
    for (final (key, body) in writes)
      if (key.startsWith('PUT') && key.contains(pathPart)) body!,
  ];

  static final _optionPath = RegExp(r'^/v1/shops/3/training-options/(\d+)$');
  static final _fieldPath = RegExp(r'^/v1/shops/3/record-fields/(\d+)$');

  late final _backend = VisitTestBackend({
    'GET /v1/shops/3/training-form': (o, b) =>
        FakeResponse(statusCode: 200, data: form),
  });

  Future<FakeResponse> _handle(RequestOptions o, Uint8List? body) async {
    final option = _optionPath.firstMatch(o.path);
    final field = _fieldPath.firstMatch(o.path);
    final isWrite =
        o.method != 'GET' &&
        (option != null ||
            field != null ||
            o.path == '/v1/shops/3/training-options' ||
            o.path == '/v1/shops/3/record-fields');
    if (!isWrite) return _backend.call(o, body);
    final sent = o.method == 'DELETE' ? null : bodyOf(body);
    writes.add(('${o.method} ${o.path}', sent));
    final gate = hold;
    if (gate != null) await gate.future;
    if (failWriteNumber == writes.length) {
      return const FakeResponse(statusCode: 500, data: 'x');
    }
    final options = form['options'] as Map<String, dynamic>;
    final fields = form['record_fields'] as Map<String, dynamic>;
    if (o.path == '/v1/shops/3/training-options') {
      final item = {
        'id': _nextId++,
        'code': null,
        'label': sent!['label'],
        'position': 999,
        'hidden': false,
      };
      (options[sent['list']] as List).add(item);
      return FakeResponse(statusCode: 201, data: item);
    }
    if (o.path == '/v1/shops/3/record-fields') {
      final item = {
        'id': _nextId++,
        'label': sent!['label'],
        'kind': sent['kind'],
        'unit': sent['unit'],
        'report_visible': sent['report_visible'],
        'position': 999,
      };
      (fields[sent['section']] as List).add(item);
      return FakeResponse(statusCode: 201, data: item);
    }
    if (option != null) {
      final id = int.parse(option.group(1)!);
      if (o.method == 'DELETE') {
        for (final list in options.values) {
          (list as List).removeWhere((e) => (e as Map)['id'] == id);
        }
        return const FakeResponse(statusCode: 204);
      }
      final item = _allOptions.firstWhere((e) => e['id'] == id);
      item.addAll(sent!);
      return FakeResponse(statusCode: 200, data: item);
    }
    final id = int.parse(field!.group(1)!);
    if (o.method == 'DELETE') {
      for (final list in fields.values) {
        (list as List).removeWhere((e) => (e as Map)['id'] == id);
      }
      return const FakeResponse(statusCode: 204);
    }
    final item = _allFields.firstWhere((e) => e['id'] == id);
    item.addAll(sent!);
    return FakeResponse(statusCode: 200, data: item);
  }

  FakeHandler get handler => _handle;
}

/// 항목 JSON.
Map<String, dynamic> optionJson(
  int id,
  String label, {
  int? position,
  String? code,
  bool hidden = false,
}) => {
  'id': id,
  'code': code,
  'label': label,
  'position': position ?? id,
  'hidden': hidden,
};

Future<CustomerTestSetup> openTrainingSettings(
  WidgetTester tester,
  TrainingSettingsServer server,
  String path, {
  String role = 'owner',
}) async {
  final setup = CustomerTestSetup(server.handler, role: role);
  addTearDown(setup.container.dispose);
  useTallView(tester, height: 2400);
  await pushOnHome<Object?>(tester, setup, path);
  return setup;
}

/// 쌓아 연 맨 위 화면의 경로.
String topLocation(CustomerTestSetup setup) => setup.container
    .read(routerProvider)
    .routerDelegate
    .currentConfiguration
    .last
    .matchedLocation;
