import 'dart:async';

import 'package:chagocnote/core/proxy/media_images.dart';
import 'package:chagocnote/core/proxy/media_picker.dart';
import 'package:chagocnote/core/proxy/speech_recognizer.dart';
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/core/time/today_provider.dart';
import 'package:chagocnote/design/widgets/app_back_button.dart';
import 'package:chagocnote/design/tokens/app_colors.dart';
import 'package:chagocnote/design/widgets/app_button.dart';
import 'package:chagocnote/design/widgets/app_choice_chip.dart';
import 'package:chagocnote/design/widgets/app_mic_button.dart';
import 'package:chagocnote/design/widgets/app_sheet_action.dart';
import 'package:chagocnote/design/widgets/dictation_text_editing_controller.dart';
import 'package:chagocnote/design/widgets/pressable.dart';
import 'package:chagocnote/features/visit/api/record_models.dart';
import 'package:chagocnote/features/visit/screens/program_screen.dart';
import 'package:chagocnote/features/visit/screens/program_sheets.dart';
import 'package:chagocnote/features/visit/screens/record_training_section.dart';
import 'package:chagocnote/features/visit/screens/record_weight_section.dart';
import 'package:chagocnote/features/visit/state/upload_job.dart';
import 'package:chagocnote/features/visit/state/upload_queue.dart';
import 'package:chagocnote/features/visit/state/visit_providers.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/customer_test_app.dart';
import '../../../support/fake_http_client_adapter.dart';
import '../../../support/leave_guard_checks.dart';
import '../../../support/upload_fakes.dart';
import '../../../support/visit_fixtures.dart';
import '../../../support/visit_test_backend.dart';
import '../../../support/scale_shots.dart';

/// 두부(101, 미용 중, 예약 메뉴 목욕)의 기록 화면 서버. [withBori]면 보리(102)가 같은 묶음·같은 상태다.
/// 기록 PUT 은 [putResponses]를 앞에서부터 쓰고, 다 쓰면 받은 대로 저장했다고 답한다.
class _Server {
  _Server({
    this.record,
    this.withBori = false,
    this.ownerOnly = false,
    this.trainingMenu = false,
  }) {
    backend = VisitTestBackend({
      'GET /v1/shops/3/training-form': (o, b) {
        formReads++;
        if (formGate != null) return formGate!.future;
        return formResponse ?? FakeResponse(statusCode: 200, data: trainingForm);
      },
      'GET /v1/shops/3/visits/101/training-draft': (o, b) {
        draftReads++;
        if (draftGate != null) return draftGate!.future;
        return draftResponse ??
            FakeResponse(statusCode: 200, data: trainingDraft);
      },
      'POST /v1/shops/3/training-options': (o, body) {
        optionPosts.add(bodyOf(body));
        return optionResponse ??
            FakeResponse(
              statusCode: 201,
              data: {
                'id': 4,
                'code': null,
                'label': optionPosts.last['label'],
                'position': 4,
                'hidden': false,
              },
            );
      },
      'GET /v1/shops/3/visits/101': (o, b) {
        detailReads++;
        return FakeResponse(
          statusCode: 200,
          data: visitDetailJson(
            visit: visitJson(status: status, ownerOnly: ownerOnly),
            group: [
              if (withBori)
                visitJson(
                  visitId: 102,
                  status: status,
                  pet: visitPetJson(petId: 12, name: '보리'),
                ),
            ],
            record: record,
          ),
        );
      },
      'GET /v1/shops/3/menus': (o, b) => FakeResponse(
        statusCode: 200,
        data: {
          'items': [
            menuJson(
              menuId: 1,
              name: '목욕',
              sortOrder: 1,
              price: 30000,
              isTraining: trainingMenu,
            ),
            menuJson(menuId: 2, name: '위생', sortOrder: 2),
            menuJson(menuId: 4, name: '전체 미용', sortOrder: 3, price: 55000),
          ],
        },
      ),
      'POST /v1/shops/3/pets/11/training-programs': (o, body) {
        programPosts.add(bodyOf(body));
        return programResponse ??
            FakeResponse(
              statusCode: 201,
              data: programJson(id: 40, title: '산책 교정', name: '산책 교정'),
            );
      },
      'GET /v1/shops/3/training-programs/31': (o, b) {
        programReads++;
        return programRead ??
            FakeResponse(statusCode: 200, data: programJson());
      },
      'PUT /v1/shops/3/training-programs/31': (o, body) {
        final sent = bodyOf(body);
        programPuts.add(sent);
        return FakeResponse(
          statusCode: 200,
          data: programJson(
            endedOn: sent['ended'] == true ? '2026-10-02' : null,
            version: 2,
          ),
        );
      },
      'DELETE /v1/shops/3/training-programs/40': (o, b) {
        programDeletes++;
        return const FakeResponse(statusCode: 204);
      },
      'PUT /v1/shops/3/visits/101/record': (o, body) {
        final sent = bodyOf(body);
        puts.add(sent);
        final gate = putGate;
        if (gate != null) {
          return gate.future.then(
            (_) => FakeResponse(statusCode: 200, data: recordJson(version: 9)),
          );
        }
        if (putResponses.isNotEmpty) return putResponses.removeAt(0);
        return FakeResponse(statusCode: 200, data: recordJson(version: 9));
      },
      'POST /v1/shops/3/visits/transitions': (o, body) {
        transitions.add(bodyOf(body));
        status = 'completed';
        return FakeResponse(
          statusCode: 200,
          data: {
            'visits': [visitJson(status: 'completed')],
          },
        );
      },
    });
  }

  Map<String, dynamic>? record;
  String status = 'in_progress';
  final bool trainingMenu;

  /// 교육 양식·초안 응답 — 테스트가 갈아 끼운다.
  Map<String, dynamic> trainingForm = trainingFormJson();
  Map<String, dynamic> trainingDraft = trainingDraftJson();
  FakeResponse? formResponse;
  FakeResponse? draftResponse;
  FakeResponse? optionResponse;
  Completer<FakeResponse>? formGate;
  Completer<FakeResponse>? draftGate;
  int formReads = 0;
  int draftReads = 0;
  final optionPosts = <Map<String, dynamic>>[];

  /// 교육 프로그램 만들기(⑰-3b) — 받은 본문과, 정하면 그 답.
  final programPosts = <Map<String, dynamic>>[];
  FakeResponse? programResponse;
  int programReads = 0;
  int programDeletes = 0;

  /// 정하면 프로그램 31 읽기가 이것으로 답한다. 끝내기(PUT)는 받은 본문을 모은다.
  FakeResponse? programRead;
  final programPuts = <Map<String, dynamic>>[];

  /// 정하면 기록 PUT 의 답이 이것이 끝날 때까지 늦는다.
  Completer<void>? putGate;
  final bool withBori;
  final bool ownerOnly;
  int detailReads = 0;
  final puts = <Map<String, dynamic>>[];
  final putResponses = <FakeResponse>[];
  final transitions = <Map<String, dynamic>>[];
  late final VisitTestBackend backend;
}

class _App {
  _App(this.server, {List<UploadJob> uploads = const []})
    : queue = FakeUploadQueue(uploads) {
    setup = CustomerTestSetup(
      server.backend.call,
      overrides: [
        todayProvider.overrideWithValue(DateTime(2026, 10, 2)),
        uploadQueueProvider.overrideWith(() => queue),
        mediaImagesProvider.overrideWithValue(images),
        mediaPickerProvider.overrideWithValue(picker),
      ],
    );
  }

  final _Server server;
  final FakeUploadQueue queue;
  final images = FakeMediaImages();
  final picker = FakeMediaPicker();
  late final CustomerTestSetup setup;
}

Future<(_App, Closed<bool>)> _open(
  WidgetTester tester,
  _Server server, {
  bool completing = false,
  List<UploadJob> uploads = const [],
  double height = 1800,
}) async {
  final app = _App(server, uploads: uploads);
  addTearDown(app.setup.container.dispose);
  useTallView(tester, height: height);
  final closed = await pushOnHome<bool>(
    tester,
    app.setup,
    '/visits/101/record${completing ? '?complete=1' : ''}',
  );
  return (app, closed);
}

Finder _button(String label) =>
    find.byWidgetPredicate((w) => w is AppButton && w.label == label);

Finder _field(String key) => find.byKey(ValueKey(key));

String _text(WidgetTester tester, String key) =>
    tester.widget<TextField>(_field(key)).controller!.text;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await settle(tester);
}

Finder _mic(String label) => find.byWidgetPredicate(
  (w) => w is AppMicButton && w.semanticLabel == '$label ${AppStrings.micLabel}',
);

bool _listening(WidgetTester tester, String label) =>
    tester.widget<AppMicButton>(_mic(label)).listening;

DictationTextEditingController _controller(WidgetTester tester, String key) =>
    tester.widget<TextField>(_field(key)).controller!
        as DictationTextEditingController;

/// 마이크를 누른다. 듣는 동안은 점이 깜빡여 settle 할 수 없다 — 몇 번만 그린다.
Future<void> _tapMic(WidgetTester tester, String label) async {
  await tester.ensureVisible(_mic(label));
  await tester.tap(_mic(label));
  await tester.pump();
  await tester.pump();
}

Map<String, dynamic> _savedRecord() => recordJson(
  weightKg: 4.0,
  careNote: '발바닥 각질',
  internalNote: '예민함',
  paymentMethod: 'transfer',
  totalAmount: 50000,
  items: [
    {'menu_id': 4, 'name': '전체 미용', 'amount': 55000},
  ],
  media: [
    recordMediaJson(mediaId: 51, phase: 'before', sortOrder: 0),
    recordMediaJson(mediaId: 52, phase: 'before', sortOrder: 1),
    recordMediaJson(mediaId: 53, phase: 'after', sortOrder: 0),
  ],
  version: 3,
);

UploadJob _job(
  String id, {
  bool running = false,
  int failures = 0,
  String? stoppedCode,
  MediaKind kind = MediaKind.photo,
  UploadStage stage = UploadStage.prepared,
}) => UploadJob(
      id: id,
      userId: 1,
      shopId: 3,
      visitId: 101,
      phase: MediaPhase.after,
      stage: stage,
      progress: 0.5,
      running: running,
      failures: failures,
      stoppedCode: stoppedCode,
      kind: kind,
    );

/// 붙은 영상 [n]편이 든 기록.
Map<String, dynamic> _videoRecord(int n, {int? durationSeconds}) => recordJson(
  media: [
    for (var i = 0; i < n; i++)
      recordMediaJson(
        mediaId: 200 + i,
        sortOrder: i,
        kind: 'video',
        durationSeconds: durationSeconds,
      ),
  ],
  version: 3,
);

void main() {
  leaveGuardTests(
    '기록 화면',
    open: (tester) async => _open(tester, _Server()),
    edit: (tester) => tester.enterText(_field('careNote'), '적던 메모'),
    screen: find.byKey(ScreenKeys.visitRecord),
    kept: find.text('적던 메모'),
  );

  testWidgets('기록 화면 — 고쳤다가 처음 값으로 되돌리면 묻지 않고, 결제 수단만 골라도 묻는다', (tester) async {
    await _open(tester, _Server());
    final first = _text(tester, 'careNote');
    await tester.enterText(_field('careNote'), '적던 메모');
    await tester.enterText(_field('careNote'), first);
    await settle(tester);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text(AppStrings.formLeaveAsk), findsNothing);
    expect(find.byKey(ScreenKeys.visitRecord), findsNothing);
  });

  testWidgets('기록 화면 — 글이 아닌 것(결제 수단)만 골라도 묻는다', (tester) async {
    await _open(tester, _Server());
    await _tap(tester, find.bySemanticsLabel(AppStrings.paymentCard));
    await settle(tester);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text(AppStrings.formLeaveAsk), findsOneWidget);
  });

  testWidgets(
    '완료 흐름: 비어 있으면 몸무게·예약 메뉴와 정가·총액을 채우고, 완료하기는 기록을 저장한 뒤 같은 묶음을 완료하고 닫힌다',
    (tester) async {
      final server = _Server(withBori: true);
      final (_, closed) = await _open(tester, server, completing: true);

      expect(find.byKey(ScreenKeys.visitRecord), findsOneWidget);
      expect(find.text(AppStrings.completeRecordTitle), findsOneWidget);
      expect(find.text('4.2'), findsOneWidget);
      expect(_text(tester, 'amount-1'), '30,000');
      expect(_text(tester, 'total'), '30,000');

      await _tap(tester, find.bySemanticsLabel(AppStrings.paymentCard));
      await tester.enterText(_field('careNote'), '  발바닥 각질  ');
      await _tap(tester, _button(AppStrings.completeWithRecord));

      expect(server.puts.single, {
        'weight_kg': 4.2,
        'care_note': '발바닥 각질',
        'internal_note': null,
        'payment_method': 'card',
        'total_amount': 30000,
        'items': [
          {'menu_id': 1, 'amount': 30000},
        ],
        'media': <Object>[],
      });
      expect(server.transitions.single, {
        'visit_ids': [101, 102],
        'action': 'complete',
      });
      expect(closed.closed, isTrue);
      expect(closed.value, isTrue);
    },
  );

  testWidgets('금액을 바꾸면 총액이 항목 합을 따라가고, 총액을 직접 고친 뒤에는 따라가지 않는다', (tester) async {
    final server = _Server();
    await _open(tester, server);

    await _tap(tester, find.bySemanticsLabel('위생'));
    expect(_text(tester, 'amount-2'), '');
    expect(_text(tester, 'total'), '30,000');
    await tester.enterText(_field('amount-2'), '10000');
    await settle(tester);
    // 적는 동안에도 천 단위 쉼표로 보인다 — 서버에는 숫자로 간다(아래의 저장 본문).
    expect(_text(tester, 'amount-2'), '10,000');
    expect(_text(tester, 'total'), '40,000');

    await tester.enterText(_field('total'), '35000');
    await tester.enterText(_field('amount-1'), '32000');
    await settle(tester);
    expect(_text(tester, 'total'), '35,000');

    await _tap(tester, find.bySemanticsLabel('목욕'));
    await _tap(tester, _button(AppStrings.save));

    expect(server.puts.single['items'], [
      {'menu_id': 2, 'amount': 10000},
    ]);
    expect(server.puts.single['total_amount'], 35000);
    expect(server.transitions, isEmpty);
  });

  testWidgets('정가 없는 메뉴만 고르면 총액은 비어 있고 금액은 0원으로 보낸다', (tester) async {
    final server = _Server()
      ..record = recordJson(media: [recordMediaJson()], version: 2);
    await _open(tester, server);
    await _tap(tester, find.bySemanticsLabel('목욕'));
    await _tap(tester, find.bySemanticsLabel('위생'));

    expect(_text(tester, 'total'), '');
    await _tap(tester, _button(AppStrings.save));

    expect(server.puts.single['items'], [
      {'menu_id': 2, 'amount': 0},
    ]);
    expect(server.puts.single['total_amount'], isNull);
    expect(server.puts.single['version'], 2);
  });

  testWidgets('적어 둔 기록은 그대로 보이고, 사진을 누르면 전/후가 바뀌고 빼면 보내지 않는다 — 읽은 버전으로 저장한다', (
    tester,
  ) async {
    final server = _Server(record: _savedRecord());
    final (app, closed) = await _open(tester, server);

    expect(find.text('4'), findsOneWidget);
    expect(_text(tester, 'amount-4'), '55,000');
    expect(_text(tester, 'total'), '50,000');
    expect(_text(tester, 'careNote'), '발바닥 각질');
    expect(_text(tester, 'internalNote'), '예민함');
    expect(app.images.urls, contains(contains('thumb/shops/3/53.jpg')));

    await _tap(tester, find.bySemanticsLabel('전 사진 2'));
    await _tap(
      tester,
      find.bySemanticsLabel('${AppStrings.removePhoto} 후 사진 2'),
    );
    await tester.enterText(_field('amount-4'), '60000');
    await _tap(tester, _button(AppStrings.save));

    final sent = server.puts.single;
    expect(sent['version'], 3);
    expect(sent['weight_kg'], 4.0);
    expect(sent['payment_method'], 'transfer');
    expect(sent['total_amount'], 50000);
    expect(sent['media'], [
      {'media_id': 51, 'phase': 'before', 'sort_order': 0},
      {'media_id': 52, 'phase': 'after', 'sort_order': 0},
    ]);
    expect(closed.value, isFalse);
  });

  testWidgets(
    '그 사이 붙은 사진으로 버전이 어긋나면(409) 다시 읽어 새 사진만 더하고 한 번 더 보낸다 — 고친 칸은 그대로',
    (tester) async {
      final server = _Server(
        record: recordJson(
          careNote: '처음 메모',
          media: [recordMediaJson(mediaId: 51)],
          version: 3,
        ),
      );
      server.putResponses.add(
        const FakeResponse(
          statusCode: 409,
          data: {'code': 'RECORD_VERSION_CONFLICT', 'message': 'x'},
        ),
      );
      final (_, closed) = await _open(tester, server);
      await tester.enterText(_field('careNote'), '고친 메모');
      // 대기열이 60번을 덧붙여 서버 기록은 버전 4가 됐다.
      server.record = recordJson(
        careNote: '처음 메모',
        media: [
          recordMediaJson(mediaId: 51),
          recordMediaJson(mediaId: 60, phase: 'after'),
        ],
        version: 4,
      );

      await _tap(tester, _button(AppStrings.save));

      expect(server.puts, hasLength(2));
      expect(server.puts.last['version'], 4);
      expect(server.puts.last['care_note'], '고친 메모');
      expect(server.puts.last['media'], [
        {'media_id': 51, 'phase': 'before', 'sort_order': 0},
        {'media_id': 60, 'phase': 'after', 'sort_order': 0},
      ]);
      expect(closed.closed, isTrue);
    },
  );

  testWidgets('두 번째도 어긋나면 문구를 보이고 화면에 남는다', (tester) async {
    final server = _Server(record: recordJson(careNote: '메모', version: 3));
    const conflict = FakeResponse(
      statusCode: 409,
      data: {'code': 'RECORD_VERSION_CONFLICT', 'message': 'x'},
    );
    server.putResponses.addAll([conflict, conflict]);
    final (_, closed) = await _open(tester, server);

    await _tap(tester, _button(AppStrings.save));

    expect(server.puts, hasLength(2));
    expect(find.textContaining('기록이 먼저 바뀌었어요'), findsOneWidget);
    expect(closed.closed, isFalse);
  });

  testWidgets('어긋나 다시 읽는데 그것마저 실패해도 쓰던 폼은 남고 문구만 보인다', (tester) async {
    final server = _Server(record: recordJson(careNote: '메모', version: 3));
    server.putResponses.add(
      const FakeResponse(
        statusCode: 409,
        data: {'code': 'RECORD_VERSION_CONFLICT', 'message': 'x'},
      ),
    );
    final ok = server.backend.routes['GET /v1/shops/3/visits/101']!;
    server.backend.routes['GET /v1/shops/3/visits/101'] = (o, b) =>
        server.detailReads > 0
        ? const FakeResponse(statusCode: 503, data: 'x')
        : ok(o, b);
    final (_, closed) = await _open(tester, server);
    await tester.enterText(find.widgetWithText(TextField, '메모'), '고쳐 쓴 메모');

    await _tap(tester, _button(AppStrings.save));

    expect(find.text('고쳐 쓴 메모'), findsOneWidget, reason: '쓰던 폼이 오류 화면으로 바뀌지 않는다');
    expect(find.textContaining('잠시 문제가 생겼어요'), findsOneWidget);
    expect(closed.closed, isFalse);
  });

  testWidgets('나중에 적고 완료는 기록을 보내지 않고 완료만 한다', (tester) async {
    final server = _Server();
    final (_, closed) = await _open(tester, server, completing: true);

    await _tap(tester, _button(AppStrings.completeWithoutRecord));

    expect(server.puts, isEmpty);
    expect(server.transitions.single['action'], 'complete');
    expect(closed.value, isTrue);
  });

  testWidgets('보호자만의 방문은 몸무게 칸이 없다', (tester) async {
    await _open(tester, _Server(ownerOnly: true));

    expect(find.text(AppStrings.weightLabel), findsNothing);
  });

  testWidgets('몸무게가 틀리면 보내지 않고 칸 아래에 알린다', (tester) async {
    final server = _Server();
    await _open(tester, server);

    await tester.enterText(find.widgetWithText(TextField, '4.2'), '0');
    await _tap(tester, _button(AppStrings.save));

    expect(find.text(AppStrings.weightInvalid), findsOneWidget);
    expect(server.puts, isEmpty);
  });

  testWidgets('예약됨에서 바로 완료할 때 몸무게가 틀리면 완료 전이도 보내지 않는다', (tester) async {
    final server = _Server()..status = 'reserved';
    final (_, closed) = await _open(tester, server, completing: true);

    await tester.enterText(find.widgetWithText(TextField, '4.2'), '0');
    await _tap(tester, _button(AppStrings.completeWithRecord));

    expect(find.text(AppStrings.weightInvalid), findsOneWidget);
    expect(server.transitions, isEmpty);
    expect(server.puts, isEmpty);
    expect(closed.closed, isFalse);
  });

  testWidgets('저장 중에는 시스템 뒤로 가기도 뒤로 버튼도 닫지 않는다 — 저장이 끝나면 완료까지 하고 닫힌다', (
    tester,
  ) async {
    final server = _Server();
    final put = Completer<FakeResponse>();
    server.backend.routes['PUT /v1/shops/3/visits/101/record'] = (o, b) =>
        put.future;
    final (_, closed) = await _open(tester, server, completing: true);

    await tester.ensureVisible(_button(AppStrings.completeWithRecord));
    await tester.tap(_button(AppStrings.completeWithRecord));
    await tester.pump(const Duration(milliseconds: 1));
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 1));
    expect(closed.closed, isFalse);
    await tester.tap(find.byType(AppBackButton), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 1));
    expect(closed.closed, isFalse);
    expect(find.byKey(ScreenKeys.visitRecord), findsOneWidget);

    put.complete(FakeResponse(statusCode: 200, data: recordJson(version: 9)));
    await settle(tester);

    expect(server.transitions.single['action'], 'complete');
    expect(closed.closed, isTrue);
    expect(closed.value, isTrue);
  });

  testWidgets('올리는 중인 사진은 진행 링, 실패해 기다리는 사진은 "대기 중"이고 빼기를 누르면 대기열에서 뺀다', (
    tester,
  ) async {
    final server = _Server();
    final (app, _) = await _open(
      tester,
      server,
      uploads: [_job('j1', running: true), _job('j2', failures: 2)],
    );

    expect(find.bySemanticsLabel(AppStrings.uploading), findsOneWidget);
    expect(find.text(AppStrings.uploadWaiting), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel(AppStrings.removeUpload).last);

    expect(app.queue.removed, ['j2']);
  });

  testWidgets('멈춘 사진은 느낌표이고, 누르면 이유와 [다시 시도]·[올리기 취소]를 보인다', (tester) async {
    final server = _Server();
    final (app, _) = await _open(
      tester,
      server,
      uploads: [
        _job('j1', stoppedCode: 'MEDIA_LIMIT_EXCEEDED'),
        _job('j2', stoppedCode: 'VISIT_NOT_FOUND'),
      ],
    );
    expect(find.byIcon(Icons.priority_high), findsNWidgets(2));
    expect(find.text(AppStrings.uploadWaiting), findsNothing);

    await _tap(tester, find.bySemanticsLabel(AppStrings.uploadStopped).first);
    expect(find.text('방문 하나에 넣을 수 있는 사진 30장이나 영상 3개를 넘었어요.'), findsOneWidget);
    await _tap(tester, find.text(AppStrings.retry));
    expect(app.queue.retried, ['j1']);

    await _tap(tester, find.bySemanticsLabel(AppStrings.uploadStopped).last);
    expect(find.text('방문을 찾을 수 없어요.'), findsOneWidget);
    await _tap(tester, find.text(AppStrings.removeUpload).last);
    expect(app.queue.removed, ['j2']);
    expect(app.queue.retried, ['j1']);
  });

  testWidgets(
    '사진 추가는 전/후를 고르고 앨범에서 고른 사진을 대기열에 넣는다 — 한도는 30장에서 서버에 붙은 사진(폼에서 뺀 것 포함)과 대기열을 뺀 것',
    (tester) async {
      final server = _Server(record: _savedRecord());
      final (app, _) = await _open(
        tester,
        server,
        uploads: [_job('j1', failures: 1)],
      );
      app.picker.picked = ['/picked/a.jpg', '/picked/b.jpg'];

      // _tap 의 ensureVisible 은 사진 줄을 옆으로 밀어 [사진 추가]를 가린다 — 보이는 채로 누른다.
      await tester.tap(
        find.bySemanticsLabel('${AppStrings.removePhoto} 전 사진 1'),
      );
      await settle(tester);
      await _tap(tester, find.bySemanticsLabel(AppStrings.addPhoto));
      await _tap(tester, find.text(AppStrings.phaseBefore).last);
      await _tap(tester, _button(AppStrings.pickFromAlbum));

      expect(app.picker.limits, [26]);
      expect(app.queue.added.single.visitId, 101);
      expect(app.queue.added.single.phase, MediaPhase.before);
      expect(app.queue.added.single.sources, [
        '/picked/a.jpg',
        '/picked/b.jpg',
      ]);
    },
  );

  testWidgets('사진 30장과 영상 3편이 다 차면 시트도 선택기도 없이 한도 문구를 보인다', (tester) async {
    final server = _Server(
      record: recordJson(
        media: [
          for (var i = 0; i < 29; i++)
            recordMediaJson(mediaId: 100 + i, sortOrder: i),
          for (var i = 0; i < 3; i++)
            recordMediaJson(mediaId: 200 + i, sortOrder: 29 + i, kind: 'video'),
        ],
        version: 3,
      ),
    );
    final (app, _) = await _open(tester, server, uploads: [_job('j1')]);

    await _tap(tester, find.bySemanticsLabel(AppStrings.addPhoto));

    expect(find.text('방문 하나에 넣을 수 있는 사진 30장이나 영상 3개를 넘었어요.'), findsOneWidget);
    expect(_button(AppStrings.takePhoto), findsNothing);
    expect(app.picker.limits, isEmpty);
    expect(app.queue.added, isEmpty);
  });

  testWidgets('선택기가 남은 자리보다 많이 돌려주면 남은 만큼만 대기열에 넣는다', (tester) async {
    final server = _Server(
      record: recordJson(
        media: [
          for (var i = 0; i < 28; i++)
            recordMediaJson(mediaId: 100 + i, sortOrder: i),
        ],
        version: 3,
      ),
    );
    final (app, _) = await _open(tester, server);
    app.picker.picked = ['/picked/a.jpg', '/picked/b.jpg', '/picked/c.jpg'];

    await _tap(tester, find.bySemanticsLabel(AppStrings.addPhoto));
    await _tap(tester, _button(AppStrings.pickFromAlbum));

    expect(app.picker.limits, [2]);
    expect(app.queue.added.single.sources, ['/picked/a.jpg', '/picked/b.jpg']);
  });

  testWidgets('추가 시트에 영상 고르기·찍기가 있고, 앨범 영상을 고르면 대기열에 넣는다', (tester) async {
    final server = _Server();
    final (app, _) = await _open(tester, server);
    app.picker
      ..pickedVideo = '/picked/v.mov'
      ..takenVideo = '/taken/v.mov';

    await _tap(tester, find.bySemanticsLabel(AppStrings.addPhoto));
    expect(_button(AppStrings.pickFromAlbum), findsOneWidget);
    expect(_button(AppStrings.takePhoto), findsOneWidget);
    expect(_button(AppStrings.takeVideo), findsOneWidget);
    await _tap(tester, _button(AppStrings.pickVideo));

    expect(app.queue.addedVideos.single.visitId, 101);
    expect(app.queue.addedVideos.single.phase, MediaPhase.after);
    expect(app.queue.addedVideos.single.source, '/picked/v.mov');
    expect(app.queue.added, isEmpty);

    await _tap(tester, find.bySemanticsLabel(AppStrings.addPhoto));
    await _tap(tester, _button(AppStrings.takeVideo));

    expect(app.picker.videoMaxSeconds, [60]);
    expect(app.queue.addedVideos.last.source, '/taken/v.mov');
  });

  testWidgets('60초를 넘긴 영상은 앞부분만 올렸다고 스낵바로 알린다', (tester) async {
    final server = _Server();
    final (app, _) = await _open(tester, server);
    app.picker.pickedVideo = '/picked/long.mov';
    app.queue.videoOutcome = VideoAddOutcome.trimmed;

    await _tap(tester, find.bySemanticsLabel(AppStrings.addPhoto));
    await _tap(tester, _button(AppStrings.pickVideo));

    expect(find.text('앞 60초만 올렸어요.'), findsOneWidget);
  });

  testWidgets('올릴 수 없는 영상은 문구만 보이고 타일은 없다', (tester) async {
    final server = _Server();
    final (app, _) = await _open(tester, server);
    app.picker.pickedVideo = '/picked/broken.mov';
    app.queue.videoOutcome = VideoAddOutcome.unsupported;

    await _tap(tester, find.bySemanticsLabel(AppStrings.addPhoto));
    await _tap(tester, _button(AppStrings.pickVideo));

    expect(find.text('이 영상은 올릴 수 없어요.'), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);
  });

  testWidgets('영상이 3편이면 영상 항목은 비활성이고 누르면 한도 문구다', (tester) async {
    final server = _Server(record: _videoRecord(2));
    final (app, _) = await _open(
      tester,
      server,
      uploads: [_job('v1', kind: MediaKind.video, failures: 1)],
    );
    app.picker.pickedVideo = '/picked/v.mov';

    await tester.tap(find.bySemanticsLabel(AppStrings.addPhoto));
    await settle(tester);

    // 사진은 남아 누를 수 있고, 영상 둘은 회색이다.
    expect(tester.widget<AppButton>(_button(AppStrings.pickFromAlbum)).onPressed, isNotNull);
    expect(tester.widget<AppButton>(_button(AppStrings.pickVideo)).onPressed, isNull);
    expect(tester.widget<AppButton>(_button(AppStrings.takeVideo)).onPressed, isNull);
    await _tap(
      tester,
      find
          .ancestor(
            of: _button(AppStrings.pickVideo),
            matching: find.byType(Pressable),
          )
          .first,
    );

    expect(find.text('방문 하나에 넣을 수 있는 사진 30장이나 영상 3개를 넘었어요.'), findsOneWidget);
    expect(app.queue.addedVideos, isEmpty);
  });

  testWidgets('영상 타일에는 재생 표시와 길이가 보인다', (tester) async {
    final server = _Server(record: _videoRecord(1, durationSeconds: 42));
    await _open(
      tester,
      server,
      // 압축 중이라 길이를 아직 모른다 — 재생 표시만.
      uploads: [
        _job('v1', kind: MediaKind.video, stage: UploadStage.preparing),
      ],
    );

    expect(find.byIcon(Icons.play_arrow_rounded), findsNWidgets(2));
    expect(find.text('0:42'), findsOneWidget);
  });

  testWidgets('200MB 를 넘어 멈춘 항목의 시트에는 [다시 시도]가 없다', (tester) async {
    final server = _Server();
    final (app, _) = await _open(
      tester,
      server,
      uploads: [
        _job('v1', kind: MediaKind.video, stoppedCode: 'MEDIA_TOO_LARGE'),
      ],
    );

    await _tap(tester, find.bySemanticsLabel(AppStrings.uploadStopped));

    expect(find.text('사진 20MB나 영상 200MB를 넘었어요.'), findsOneWidget);
    expect(find.text(AppStrings.retry), findsNothing);
    await _tap(tester, find.text(AppStrings.removeUpload).last);
    expect(app.queue.removed, ['v1']);
  });

  testWidgets('대기열이 사진을 붙여 상세를 다시 읽으면 새 사진이 폼에 들어오고, 저장에 함께 간다', (
    tester,
  ) async {
    final server = _Server(
      record: recordJson(media: [recordMediaJson(mediaId: 51)], version: 3),
    );
    final (app, _) = await _open(tester, server);
    server.record = recordJson(
      media: [
        recordMediaJson(mediaId: 51),
        recordMediaJson(mediaId: 61, phase: 'after'),
      ],
      version: 4,
    );

    app.setup.container.invalidate(visitDetailProvider);
    await settle(tester);

    expect(find.bySemanticsLabel('후 사진 1'), findsOneWidget);
    server.putResponses.add(
      FakeResponse(statusCode: 200, data: recordJson(version: 5)),
    );
    await _tap(tester, _button(AppStrings.save));
    expect(
      (server.puts.single['media'] as List).map((m) => (m as Map)['media_id']),
      [51, 61],
    );
  });

  group('말로 기록하기', () {
    testWidgets('케어 메모의 마이크를 누르면 듣기 시작하고, partial 이 커서 자리에 회색으로, final 이 굳어 들어간다', (
      tester,
    ) async {
      final server = _Server(record: recordJson(careNote: '앞뒤', version: 3));
      final (app, _) = await _open(tester, server);
      final speech = app.setup.speech;
      final care = _controller(tester, 'careNote');
      care.selection = const TextSelection.collapsed(offset: 1);

      await _tapMic(tester, AppStrings.careNoteLabel);
      expect(_listening(tester, AppStrings.careNoteLabel), isTrue);
      expect(_listening(tester, AppStrings.internalNoteLabel), isFalse);
      expect(speech.starts, ['ko-KR']);

      speech.emitPartial('안녕');
      await tester.pump();
      expect(care.text, '앞안녕뒤');
      expect(care.pending, const TextRange(start: 1, end: 3));

      speech.emitFinal('안녕하세요');
      await tester.pump();
      expect(care.text, '앞안녕하세요뒤');
      expect(care.pending, isNull);

      await _tapMic(tester, AppStrings.careNoteLabel);
      expect(_listening(tester, AppStrings.careNoteLabel), isFalse);
      expect(speech.stops, 1);
      await _tap(tester, _button(AppStrings.save));
      expect(server.puts.single['care_note'], '앞안녕하세요뒤');
    });

    testWidgets('듣는 중에 내부 메모의 마이크를 누르면 앞 것이 끝나고 뒤 것이 시작한다', (tester) async {
      final (app, _) = await _open(tester, _Server());
      final speech = app.setup.speech;

      await _tapMic(tester, AppStrings.careNoteLabel);
      speech.emitPartial('발바닥');
      await tester.pump();
      await _tapMic(tester, AppStrings.internalNoteLabel);

      expect(_listening(tester, AppStrings.careNoteLabel), isFalse);
      expect(_listening(tester, AppStrings.internalNoteLabel), isTrue);
      // 시작 전에 두 칸을 다 cancel 한다 — 늦으면 뒤 칸의 네이티브 세션을 끊고, 끝난 칸의 늦은 final 이
      // 섞인다. 포커스가 옮겨 가도 앞 칸은 이미 끝나 다시 cancel 하지 않는다.
      expect(speech.calls, [
        'cancel',
        'cancel',
        'start',
        'cancel',
        'cancel',
        'start',
      ]);
      expect(_text(tester, 'careNote'), '발바닥');
      expect(_controller(tester, 'careNote').pending, isNull);

      speech.emitFinal('예민함');
      await tester.pump();
      expect(_text(tester, 'careNote'), '발바닥');
      expect(_text(tester, 'internalNote'), '예민함');
      await _tapMic(tester, AppStrings.internalNoteLabel);
    });

    testWidgets('지원하지 않는 기기면 안내 스낵바가 뜨고 시작하지 않는다', (tester) async {
      final (app, _) = await _open(tester, _Server());
      app.setup.speech.availabilityResult = const SpeechAvailability(
        supported: false,
        reason: SpeechUnsupported.device,
      );

      await _tap(tester, _mic(AppStrings.careNoteLabel));

      expect(find.text(AppStrings.dictationUnsupported), findsOneWidget);
      expect(app.setup.speech.starts, isEmpty);
      expect(_listening(tester, AppStrings.careNoteLabel), isFalse);
    });

    testWidgets('권한을 거부하면 안내와 [설정 열기]가 뜨고 누르면 설정을 연다', (tester) async {
      final (app, _) = await _open(tester, _Server());
      app.setup.speech.permissionResult = SpeechPermission.denied;

      await _tap(tester, _mic(AppStrings.careNoteLabel));

      expect(find.text(AppStrings.dictationDenied), findsOneWidget);
      expect(app.setup.speech.starts, isEmpty);
      await _tap(tester, find.text(AppStrings.openSettings));
      expect(app.setup.speech.settingsOpened, 1);
    });

    testWidgets('권한 거부 안내가 뜬 채 화면을 나간 뒤 [설정 열기]를 눌러도 설정을 연다', (tester) async {
      final (app, closed) = await _open(tester, _Server());
      app.setup.speech.permissionResult = SpeechPermission.denied;

      await _tap(tester, _mic(AppStrings.careNoteLabel));
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(closed.closed, isTrue);

      // 스낵바는 루트에 떠 있어 화면이 닫혀도 남는다.
      await _tap(tester, find.text(AppStrings.openSettings));
      expect(tester.takeException(), isNull);
      expect(app.setup.speech.settingsOpened, 1);
    });

    testWidgets('앞 칸의 cancel 을 기다리는 사이 화면을 나가면 뒤 칸을 시작하지 않는다', (tester) async {
      final (app, closed) = await _open(tester, _Server());
      final speech = app.setup.speech;

      await _tapMic(tester, AppStrings.careNoteLabel);
      final gate = speech.cancelGate = Completer<void>();
      await _tapMic(tester, AppStrings.internalNoteLabel);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(closed.closed, isTrue);

      gate.complete();
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(speech.starts, ['ko-KR']);
    });

    testWidgets('아무 말도 못 알아들으면 문구가 뜬다', (tester) async {
      final (app, _) = await _open(tester, _Server());

      await _tapMic(tester, AppStrings.careNoteLabel);
      app.setup.speech.emitError(SpeechErrorCode.noSpeech);
      await settle(tester);

      expect(find.text(AppStrings.dictationNoSpeech), findsOneWidget);
      expect(_listening(tester, AppStrings.careNoteLabel), isFalse);
      expect(_text(tester, 'careNote'), '');
    });

    testWidgets('다른 칸을 누르면 듣기가 끝난다', (tester) async {
      final (app, _) = await _open(tester, _Server());

      await _tapMic(tester, AppStrings.careNoteLabel);
      await tester.tap(_field('internalNote'));
      await settle(tester);

      // 시작 전 두 칸의 cancel 에 더해 포커스가 옮겨 가며 한 번.
      expect(app.setup.speech.cancels, 3);
      expect(_listening(tester, AppStrings.careNoteLabel), isFalse);
    });

    testWidgets('화면을 나가면 cancel 한다', (tester) async {
      final (app, closed) = await _open(tester, _Server());

      await _tapMic(tester, AppStrings.careNoteLabel);
      await tester.binding.handlePopRoute();
      await settle(tester);

      expect(closed.closed, isTrue);
      // 시작 전 두 칸, 포커스를 잃으며 한 번, dispose 가 두 칸.
      expect(app.setup.speech.cancels, 5);
    });

    testWidgets('포커스를 잃었다는 알림 없이 화면이 사라져도 cancel 한다', (tester) async {
      final (app, _) = await _open(tester, _Server());

      await _tapMic(tester, AppStrings.careNoteLabel);
      // 뒤로 가기는 포커스가 먼저 떠나 칸의 리스너가 끝낸다 — 앱째 내려 dispose 만 남긴다.
      await tester.pumpWidget(const SizedBox());

      // 시작 전 두 칸, dispose 가 두 칸.
      expect(app.setup.speech.cancels, 4);
    });

    testWidgets('앱이 뒤로 가면 듣던 세션을 cancel 한다', (tester) async {
      final (app, _) = await _open(tester, _Server());
      final speech = app.setup.speech;

      await _tapMic(tester, AppStrings.careNoteLabel);
      final before = speech.cancels;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();

      expect(speech.cancels, greaterThan(before));
      expect(_listening(tester, AppStrings.careNoteLabel), isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });
  });

  testWidgets('기록 화면 골든', (tester) async {
    final server = _Server(record: _savedRecord());
    final (app, _) = await _open(
      tester,
      server,
      completing: true,
      uploads: [_job('j1', running: true)],
    );
    await tester.runAsync(
      () => precacheImage(
        app.images.image,
        tester.element(find.byKey(ScreenKeys.visitRecord)),
      ),
    );
    tester.view.physicalSize = const Size(390, 1400);
    await tester.pumpAndSettle();

    await expectLater(
      find.byKey(ScreenKeys.visitRecord),
      matchesGoldenFile('goldens/record_screen.png'),
    );
  });

  group('교육 부분', () {
    const tall = 4000.0;

    Finder chip(String label) => find.widgetWithText(AppChoiceChip, label);
    Finder closedRow() => find.byType(TrainingClosedRow);
    // 열린 교육 부분의 프로그램 줄 — 줄 글자에 기대지 않고 끝의 화살표로 찾는다.
    Finder programLine() => find.descendant(
      of: find.byType(RecordTrainingSection),
      matching: find.byIcon(Icons.chevron_right),
    );
    Finder level(String who, int value) =>
        find.byKey(ValueKey('level-$who-$value'));

    bool chipPicked(WidgetTester tester, String label) {
      final box = tester
          .widgetList<Container>(
            find.descendant(of: chip(label), matching: find.byType(Container)),
          )
          .map((c) => c.decoration)
          .whereType<BoxDecoration>()
          .single;
      return box.color == AppColors.ink;
    }

    bool levelPicked(WidgetTester tester, String who, int value) {
      final box = tester
          .widgetList<Container>(
            find.descendant(
              of: level(who, value),
              matching: find.byType(Container),
            ),
          )
          .map((c) => c.decoration)
          .whereType<BoxDecoration>()
          .first;
      return box.color == AppColors.ink;
    }

    Map<String, dynamic> formWith({
      bool hideNote = false,
      Set<String> hide = const {},
      List<Map<String, dynamic>> grooming = const [],
      List<Map<String, dynamic>> training = const [],
    }) {
      final form = trainingFormJson(
        groomingFields: grooming,
        trainingFields: training,
      );
      if (hideNote) {
        final fields = form['fields'] as List;
        final note = fields.firstWhere((f) => (f as Map)['code'] == 'note');
        (note as Map<String, dynamic>)['hidden'] = true;
      }
      for (final f in form['fields'] as List) {
        final m = f as Map<String, dynamic>;
        if (hide.contains(m['code'])) m['hidden'] = true;
      }
      return form;
    }

    Map<String, dynamic> savedWithTraining({
      String? goal = '목줄 당기지 않기',
      String? note,
      List<Map<String, dynamic>>? activities,
      List<Map<String, dynamic>>? reactions,
      int? tension,
      int? programId,
      String? programTitle,
      List<Map<String, dynamic>>? fieldValues,
    }) => recordJson(
      careNote: '발바닥 각질',
      version: 3,
      training: trainingJson(
        programId: programId,
        programTitle: programTitle,
        goal: goal,
        note: note,
        activities: activities ?? [],
        reactions: reactions ?? [],
        tension: tension,
      ),
      fieldValues: fieldValues,
    );

    Map<String, dynamic> trainingOf(_Server server) =>
        server.puts.single['training'] as Map<String, dynamic>;

    testWidgets('교육을 쓰지 않는 기록의 요청에는 training·field_values 키가 없다', (tester) async {
      final server = _Server();
      await _open(tester, server, height: tall);

      expect(closedRow(), findsOneWidget);
      await _tap(tester, _button(AppStrings.save));

      expect(server.puts.single.containsKey('training'), isFalse);
      expect(server.puts.single.containsKey('field_values'), isFalse);
    });

    testWidgets('양식이 늦게 와도 폼은 먼저 보이고 저장할 수 있다', (tester) async {
      final server = _Server(record: savedWithTraining())
        ..formGate = Completer<FakeResponse>();
      await _open(tester, server, height: tall);

      expect(_field('careNote'), findsOneWidget);
      expect(closedRow(), findsNothing);
      await _tap(tester, _button(AppStrings.save));

      expect(server.puts.single.containsKey('training'), isFalse);
      expect(server.puts.single.containsKey('field_values'), isFalse);
      server.formGate!.complete(
        FakeResponse(statusCode: 200, data: server.trainingForm),
      );
      await settle(tester);
    });

    testWidgets('양식이 막 왔을 때 곧바로 저장해도 저장된 교육 부분과 칸 값이 지워지지 않는다', (tester) async {
      final server = _Server(
        record: savedWithTraining(
          fieldValues: [
            fieldValueJson(fieldId: 7, kind: 'text', label: '쓴 샴푸', text: '순한 샴푸'),
          ],
        ),
      )..formGate = Completer<FakeResponse>();
      server.trainingForm = formWith(
        grooming: [recordFieldJson(id: 7, label: '쓴 샴푸', kind: 'text')],
      );
      await _open(tester, server, height: tall);

      server.formGate!.complete(
        FakeResponse(statusCode: 200, data: server.trainingForm),
      );
      // 프레임 없이 마이크로태스크만 — 양식은 왔지만 화면은 아직 다시 그리지 않았다.
      await tester.idle();
      await tester.tap(_button(AppStrings.save));
      await settle(tester);

      final sent = server.puts.single;
      if (sent.containsKey('training')) expect(sent['training'], isNotNull);
      expect(sent['field_values'], isNot(<Object>[]));
      if (sent.containsKey('field_values')) {
        expect(sent['field_values'], [
          {'field_id': 7, 'text': '순한 샴푸'},
        ]);
      }
    });

    testWidgets('처음에 없던 교육 부분이 다른 기기에서 생겨도 닫힌 채 저장하면 지우지 않는다', (tester) async {
      final server = _Server(record: recordJson(careNote: '메모', version: 2));
      final (app, _) = await _open(tester, server, height: tall);
      expect(closedRow(), findsOneWidget);

      server.record = savedWithTraining();
      app.setup.container.invalidate(visitDetailProvider);
      await settle(tester);
      await _tap(tester, _button(AppStrings.save));

      expect(server.puts.single.containsKey('training'), isFalse);
    });

    testWidgets('양식을 읽지 못하면 그 자리에 다시 시도가 보이고 저장은 된다', (tester) async {
      final server = _Server(record: savedWithTraining())
        ..formResponse = const FakeResponse(statusCode: 500, data: 'x');
      await _open(tester, server, height: tall);

      expect(find.text(AppStrings.trainingLoadFailed), findsOneWidget);
      expect(find.text(AppStrings.retry), findsOneWidget);
      await _tap(tester, _button(AppStrings.save));

      expect(server.puts.single.containsKey('training'), isFalse);
      expect(server.puts.single.containsKey('field_values'), isFalse);
    });

    testWidgets('닫힌 한 줄을 누르면 열리고 지난 회차의 다음에 할 것이 목표에 채워져 있다', (tester) async {
      final server = _Server()
        ..trainingDraft = trainingDraftJson(goal: '앉아 기다리기');
      await _open(tester, server, height: tall);

      expect(_field('training-goal'), findsNothing);
      await _tap(tester, closedRow());

      expect(closedRow(), findsNothing);
      expect(_text(tester, 'training-goal'), '앉아 기다리기');
      expect(_text(tester, 'training-note'), '');
    });

    testWidgets('진행 중인 프로그램이 하나면 닫힌 줄에 이름과 회차가 보이고 열면 이어져 있다', (tester) async {
      final server = _Server()
        ..trainingDraft = trainingDraftJson(
          programs: [draftProgramJson()],
          programId: 31,
        );
      await _open(tester, server, height: tall);

      expect(
        find.bySemanticsLabel('교육 기록 추가, 입질 없는 미용 5회차'),
        findsOneWidget,
      );
      await _tap(tester, closedRow());
      expect(find.bySemanticsLabel('입질 없는 미용, 5회차'), findsOneWidget);
      await _tap(tester, _button(AppStrings.save));

      expect(trainingOf(server)['program_id'], 31);
    });

    testWidgets('누르기 세 번이면 가장 짧은 교육 기록이 적힌다', (tester) async {
      final server = _Server();
      await _open(tester, server, height: tall);

      await _tap(tester, closedRow());
      await _tap(tester, chip('매트'));
      await _tap(tester, level('tension', 2));
      await _tap(tester, _button(AppStrings.save));

      final training = trainingOf(server);
      expect(training['activity_ids'], [1]);
      expect(training['tension'], 2);
      expect(training['reactions'], <Object>[]);
    });

    testWidgets('교육 메뉴가 든 방문은 열린 채 시작한다', (tester) async {
      final server = _Server(trainingMenu: true);
      await _open(tester, server, height: tall);

      expect(closedRow(), findsNothing);
      expect(_field('training-goal'), findsOneWidget);
    });

    testWidgets('교육 메뉴가 들었어도 이미 적은 기록이면 저절로 열지 않는다', (tester) async {
      final server = _Server(
        trainingMenu: true,
        record: recordJson(careNote: '메모', version: 2),
      );
      await _open(tester, server, height: tall);

      expect(closedRow(), findsOneWidget);
      expect(_field('training-goal'), findsNothing);
    });

    testWidgets('저장된 교육 부분은 열린 채 적은 그대로 보인다', (tester) async {
      final server = _Server(
        record: savedWithTraining(
          activities: [
            {'id': 1, 'label': '매트'},
          ],
          reactions: [
            {'option_id': 12, 'label': '드라이', 'level': 3},
          ],
          tension: 4,
        ),
      );
      await _open(tester, server, height: tall);

      expect(_text(tester, 'training-goal'), '목줄 당기지 않기');
      expect(chipPicked(tester, '매트'), isTrue);
      expect(chipPicked(tester, '욕조'), isFalse);
      expect(levelPicked(tester, '12', 3), isTrue);
      expect(levelPicked(tester, 'tension', 4), isTrue);
    });

    testWidgets('다른 칸만 고쳐 저장하면 끈 칸의 값과 지운 항목이 그대로 실린다', (tester) async {
      final server = _Server(
        record: savedWithTraining(
          note: '숨겨 둔 메모',
          activities: [
            {'id': 1, 'label': '매트'},
            {'id': 99, 'label': '지운 것'},
          ],
        ),
      )..trainingForm = formWith(hideNote: true);
      await _open(tester, server, height: tall);

      expect(_field('training-note'), findsNothing);
      await tester.enterText(_field('careNote'), '고친 메모');
      await _tap(tester, _button(AppStrings.save));

      final training = trainingOf(server);
      expect(training['note'], '숨겨 둔 메모');
      expect(training['activity_ids'], [1, 99]);
    });

    testWidgets('빼기는 적은 것이 있으면 묻고, 빼고 저장하면 training 이 null 이다', (tester) async {
      final server = _Server(record: savedWithTraining());
      await _open(tester, server, height: tall);

      await _tap(tester, find.bySemanticsLabel(AppStrings.trainingRemove));
      expect(find.text(AppStrings.trainingRemoveAsk), findsOneWidget);
      expect(find.text(AppStrings.trainingRemoveNote), findsOneWidget);
      await _tap(tester, _button(AppStrings.trainingRemoveConfirm));

      expect(closedRow(), findsOneWidget);
      await _tap(tester, _button(AppStrings.save));
      expect(server.puts.single.containsKey('training'), isTrue);
      expect(server.puts.single['training'], isNull);
    });

    testWidgets('적은 것이 없으면 묻지 않고 닫는다', (tester) async {
      final server = _Server();
      await _open(tester, server, height: tall);

      await _tap(tester, closedRow());
      await _tap(tester, find.bySemanticsLabel(AppStrings.trainingRemove));

      expect(find.text(AppStrings.trainingRemoveAsk), findsNothing);
      expect(closedRow(), findsOneWidget);
    });

    testWidgets('저장된 교육 부분이 없던 기록에서 열었다 빼면 training 키가 없다', (tester) async {
      final server = _Server();
      await _open(tester, server, height: tall);

      await _tap(tester, closedRow());
      await _tap(tester, find.bySemanticsLabel(AppStrings.trainingRemove));
      await _tap(tester, _button(AppStrings.save));

      expect(server.puts.single.containsKey('training'), isFalse);
    });

    testWidgets('초안을 읽지 못하면 열지 않고 알린다', (tester) async {
      final server = _Server()
        ..draftResponse = const FakeResponse(statusCode: 500, data: 'x');
      await _open(tester, server, height: tall);

      await _tap(tester, closedRow());

      expect(find.textContaining('잠시 문제가 생겼어요'), findsOneWidget);
      expect(closedRow(), findsOneWidget);
      expect(_field('training-goal'), findsNothing);
      expect(server.draftReads, 2, reason: '한 번 다시 읽어 본다');
    });

    testWidgets('초안이 읽는 중이면 줄이 busy 로 보이다가 오면 저절로 열린다', (tester) async {
      final server = _Server()..draftGate = Completer<FakeResponse>();
      await _open(tester, server, height: tall);

      // 스피너가 도는 동안은 settle 할 수 없다 — 몇 번만 그린다.
      await tester.tap(closedRow());
      await tester.pump();
      await tester.pump();
      expect(tester.widget<TrainingClosedRow>(closedRow()).busy, isTrue);

      server.draftGate!.complete(
        FakeResponse(
          statusCode: 200,
          data: trainingDraftJson(goal: '늦게 온 목표'),
        ),
      );
      await settle(tester);

      expect(_text(tester, 'training-goal'), '늦게 온 목표');
    });

    testWidgets('항목을 더하면 목록에 생기고 골라져 있다', (tester) async {
      final server = _Server();
      await _open(tester, server, height: tall);
      await _tap(tester, closedRow());
      await tester.enterText(_field('training-goal'), '적던 목표');

      await _tap(tester, _field('add-activity'));
      await tester.enterText(_field('option-name'), '빗질 놀이');
      server.trainingForm = trainingFormJson(
        activities: [
          for (final (i, l) in ['매트', '욕조', '놀이', '빗질 놀이'].indexed)
            {
              'id': i + 1,
              'code': null,
              'label': l,
              'position': i + 1,
              'hidden': false,
            },
        ],
      );
      await _tap(tester, _button(AppStrings.trainingOptionSubmit));

      expect(server.optionPosts.single, {'list': 'activity', 'label': '빗질 놀이'});
      expect(_field('option-name'), findsNothing);
      expect(chipPicked(tester, '빗질 놀이'), isTrue);
      expect(_text(tester, 'training-goal'), '적던 목표', reason: '양식이 다시 읽혀도 적던 글이 남는다');
      await _tap(tester, _button(AppStrings.save));
      expect(trainingOf(server)['activity_ids'], [4]);
    });

    testWidgets('한 것만 적어 둔 기록을 다시 열어 상황의 수를 고르면 그날 전체가 따라온다', (tester) async {
      final server = _Server(
        record: savedWithTraining(
          activities: [
            {'id': 1, 'label': '매트'},
          ],
        ),
      );
      await _open(tester, server, height: tall);

      await _tap(tester, chip('드라이'));
      await _tap(tester, level('12', 3));
      await _tap(tester, _button(AppStrings.save));

      expect(trainingOf(server)['tension'], 3);
    });

    testWidgets('초안을 기다리는 사이 생긴 교육 부분을 열어 빼면 training 이 null 이다', (tester) async {
      final server = _Server(trainingMenu: true)
        ..draftGate = Completer<FakeResponse>();
      final (app, _) = await _open(tester, server, height: tall);
      expect(closedRow(), findsOneWidget);

      server.record = savedWithTraining();
      app.setup.container.invalidate(visitDetailProvider);
      await settle(tester);
      expect(closedRow(), findsNothing);
      expect(_field('training-goal'), findsOneWidget);

      await _tap(tester, find.bySemanticsLabel(AppStrings.trainingRemove));
      await _tap(tester, _button(AppStrings.trainingRemoveConfirm));
      await _tap(tester, _button(AppStrings.save));

      expect(server.puts.single.containsKey('training'), isTrue);
      expect(server.puts.single['training'], isNull);
    });

    testWidgets('교육 메뉴 방문에서 초안을 읽지 못하면 닫힌 채이고 저장에 training 키가 없다', (tester) async {
      final server = _Server(trainingMenu: true)
        ..draftResponse = const FakeResponse(statusCode: 500, data: 'x');
      await _open(tester, server, height: tall);

      expect(closedRow(), findsOneWidget);
      expect(find.text(AppStrings.trainingAdd), findsOneWidget);
      await _tap(tester, _button(AppStrings.save));

      expect(server.puts.single.containsKey('training'), isFalse);
    });

    testWidgets('항목을 더한 뒤 양식을 다시 읽지 못해도 그 항목이 골라진 채 보인다', (tester) async {
      final server = _Server();
      await _open(tester, server, height: tall);
      await _tap(tester, closedRow());

      await _tap(tester, _field('add-activity'));
      await tester.enterText(_field('option-name'), '빗질 놀이');
      server.formResponse = const FakeResponse(statusCode: 500, data: 'x');
      await _tap(tester, _button(AppStrings.trainingOptionSubmit));

      expect(chipPicked(tester, '빗질 놀이'), isTrue);
      await _tap(tester, _button(AppStrings.save));
      expect(trainingOf(server)['activity_ids'], [4]);
    });

    testWidgets('항목 더하기가 실패하면 시트가 남아 까닭을 보인다', (tester) async {
      final server = _Server()
        ..optionResponse = const FakeResponse(statusCode: 500, data: 'x');
      await _open(tester, server, height: tall);
      await _tap(tester, closedRow());

      await _tap(tester, _field('add-situation'));
      await tester.enterText(_field('option-name'), '산책');
      await _tap(tester, _button(AppStrings.trainingOptionSubmit));

      expect(_field('option-name'), findsOneWidget);
      expect(find.textContaining('잠시 문제가 생겼어요'), findsOneWidget);
    });

    testWidgets('빈 이름으로는 항목을 보내지 않는다', (tester) async {
      final server = _Server();
      await _open(tester, server, height: tall);
      await _tap(tester, closedRow());

      await _tap(tester, _field('add-activity'));
      await tester.enterText(_field('option-name'), '   ');
      await _tap(tester, _button(AppStrings.trainingOptionSubmit));

      expect(server.optionPosts, isEmpty);
      expect(_field('option-name'), findsOneWidget);
    });

    testWidgets('미용 부분의 매장 칸은 내부 메모 아래에 있고 값이 실린다', (tester) async {
      final server = _Server()
        ..trainingForm = formWith(
          grooming: [recordFieldJson(id: 7, label: '쓴 샴푸', kind: 'text')],
        );
      await _open(tester, server, height: tall);

      expect(
        tester.getTopLeft(_field('field-7')).dy,
        greaterThan(tester.getTopLeft(_field('internalNote')).dy),
      );
      await tester.enterText(_field('field-7'), '순한 샴푸');
      await _tap(tester, _button(AppStrings.save));

      expect(server.puts.single['field_values'], [
        {'field_id': 7, 'text': '순한 샴푸'},
      ]);
    });

    testWidgets('교육 부분의 매장 칸은 교육 부분이 열려 있을 때만 보이고 실린다', (tester) async {
      final server = _Server()
        ..trainingForm = formWith(
          training: [recordFieldJson(id: 8, label: '간식', kind: 'text')],
        );
      await _open(tester, server, height: tall);

      expect(_field('field-8'), findsNothing);
      await _tap(tester, closedRow());
      expect(_field('field-8'), findsOneWidget);
      await tester.enterText(_field('field-8'), '닭가슴살');
      await _tap(tester, _button(AppStrings.save));

      expect(server.puts.single['field_values'], [
        {'field_id': 8, 'text': '닭가슴살'},
      ]);
    });

    testWidgets('틀린 수는 그 칸 아래에 문구가 보이고 보내지 않는다', (tester) async {
      final server = _Server()
        ..trainingForm = formWith(
          grooming: [
            recordFieldJson(id: 7, label: '털 길이', kind: 'number', unit: 'cm'),
          ],
        );
      await _open(tester, server, height: tall);

      await tester.enterText(_field('field-7'), '1.25');
      await _tap(tester, _button(AppStrings.save));

      expect(find.text(AppStrings.fieldNumberInvalid), findsOneWidget);
      expect(server.puts, isEmpty);
    });

    group('틀린 수 칸으로 굴린다', () {
      const height = 640.0;
      // 글 칸 열둘 — 첫 수 칸과 [저장] 사이를 화면 높이보다 멀리 벌린다.
      final fillers = [
        for (var i = 0; i < 12; i++)
          recordFieldJson(
            id: 20 + i,
            label: '칸 $i',
            kind: 'text',
            position: 2 + i,
          ),
      ];

      // 폼의 세로 목록(사진 줄은 가로 목록이다).
      final form = find.byWidgetPredicate(
        (w) => w is ListView && w.scrollDirection == Axis.vertical,
      );
      Rect formRect(WidgetTester tester) => tester.getRect(form);

      // 목록이 게으르게 그려 화면에서 먼 것은 아직 없다 — 굴려 가며 찾는다.
      Future<void> scrollTo(WidgetTester tester, Finder finder) async {
        await tester.scrollUntilVisible(
          finder,
          200,
          scrollable: find
              .descendant(of: form, matching: find.byType(Scrollable))
              .first,
        );
        await tester.pumpAndSettle();
      }

      void expectShown(WidgetTester tester, Finder finder) {
        final shown = formRect(tester);
        final rect = tester.getRect(finder);
        expect(rect.top, greaterThanOrEqualTo(shown.top));
        expect(rect.bottom, lessThanOrEqualTo(shown.bottom));
      }

      testWidgets('화면 아래쪽 수 칸이 틀리면 [저장] 뒤 그 칸과 문구가 보이게 굴린다', (tester) async {
        final server = _Server()
          ..trainingForm = formWith(
            grooming: [
              recordFieldJson(id: 7, label: '털 길이', kind: 'number', unit: 'cm'),
              ...fillers,
            ],
          );
        await _open(tester, server, height: height);

        await scrollTo(tester, _field('field-7'));
        await tester.enterText(_field('field-7'), '1.25');
        await scrollTo(tester, _button(AppStrings.save));
        expect(
          tester.getRect(_field('field-7')).bottom,
          lessThan(formRect(tester).top),
          reason: '[저장]을 누를 때 그 칸은 화면 위로 벗어나 있다',
        );
        await _tap(tester, _button(AppStrings.save));

        expect(server.puts, isEmpty);
        expectShown(tester, _field('field-7'));
        expectShown(tester, find.text(AppStrings.fieldNumberInvalid));
      });

      testWidgets('멀리 있어 아직 그리지 않은 교육 부분의 수 칸으로도 굴린다', (tester) async {
        final server = _Server()
          ..trainingForm = formWith(
            grooming: fillers,
            training: [recordFieldJson(id: 8, label: '간식 수', kind: 'number')],
          );
        await _open(tester, server, height: height);
        await _tap(tester, closedRow());

        await scrollTo(tester, _field('field-8'));
        await tester.enterText(_field('field-8'), '1.25');
        // 다른 곳을 눌러 칸을 떠났다 — 화면에서 멀어지면 그 칸은 그려 두지 않는다.
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await scrollTo(tester, _button(AppStrings.save));
        await _tap(tester, _button(AppStrings.save));

        expect(server.puts, isEmpty);
        expectShown(tester, _field('field-8'));
        expectShown(tester, find.text(AppStrings.fieldNumberInvalid));
      });
    });

    testWidgets('지운 칸의 저장된 값은 화면에 없지만 그대로 실린다', (tester) async {
      final server = _Server(
        record: recordJson(
          careNote: '메모',
          version: 2,
          fieldValues: [
            fieldValueJson(
              fieldId: 99,
              kind: 'text',
              label: '지운 칸',
              text: '남은 값',
            ),
          ],
        ),
      );
      await _open(tester, server, height: tall);

      expect(_field('field-99'), findsNothing);
      await _tap(tester, _button(AppStrings.save));

      expect(server.puts.single['field_values'], [
        {'field_id': 99, 'text': '남은 값'},
      ]);
    });

    testWidgets('버전이 어긋나 다시 보낼 때 교육 부분의 고친 값이 실린다', (tester) async {
      final server = _Server(record: savedWithTraining());
      server.putResponses.add(
        const FakeResponse(
          statusCode: 409,
          data: {'code': 'RECORD_VERSION_CONFLICT', 'message': 'x'},
        ),
      );
      await _open(tester, server, height: tall);
      await tester.enterText(_field('training-goal'), '고친 목표');

      await _tap(tester, _button(AppStrings.save));

      expect(server.puts, hasLength(2));
      expect((server.puts.last['training'] as Map)['goal'], '고친 목표');
    });

    // 미룬 것 529 — 다른 기기가 프로그램을 만들며 이 기록을 이으면 서버가 버전을 올린다. 다시 읽은 뒤의 저장이
    // 화면이 처음 본 (이어지지 않은) 교육 부분을 그대로 보내 이음을 풀면 안 된다.
    Map<String, dynamic> linkedElsewhere() =>
        savedWithTraining(programId: 40, programTitle: '산책 교정')..['version'] = 4;
    const conflict = FakeResponse(
      statusCode: 409,
      data: {'code': 'RECORD_VERSION_CONFLICT', 'message': 'x'},
    );

    testWidgets('다른 기기가 프로그램에 이은 뒤 저장하면 다시 읽은 뒤의 저장이 이음을 풀지 않고 적던 글은 그대로 실린다', (
      tester,
    ) async {
      final server = _Server(record: savedWithTraining());
      server.putResponses.add(conflict);
      final (_, closed) = await _open(tester, server, height: tall);
      await tester.enterText(
        find.descendant(of: find.byType(RecordWeightSection), matching: find.byType(TextField)),
        '5.1',
      );
      await tester.enterText(_field('careNote'), '고친 메모');
      await tester.enterText(_field('internalNote'), '고친 내부 메모');
      await tester.enterText(_field('training-goal'), '고친 목표');
      await _tap(tester, find.bySemanticsLabel(AppStrings.paymentCard));
      server.record = linkedElsewhere();

      await _tap(tester, _button(AppStrings.save));

      expect(server.puts, hasLength(2));
      expect((server.puts.first['training'] as Map)['program_id'], isNull);
      final last = server.puts.last;
      expect(last['version'], 4);
      expect((last['training'] as Map)['program_id'], 40);
      expect((last['training'] as Map)['goal'], '고친 목표');
      expect(last['weight_kg'], 5.1);
      expect(last['care_note'], '고친 메모');
      expect(last['internal_note'], '고친 내부 메모');
      expect(last['payment_method'], 'card');
      expect(find.text(AppStrings.recordProgramLinkedElsewhere), findsOneWidget);
      expect(closed.closed, isTrue);
    });

    testWidgets('이 화면에서 고른 프로그램은 다시 읽어도 그대로 보내고 따로 알리지 않는다', (tester) async {
      final server = _Server(record: savedWithTraining())
        ..trainingDraft = trainingDraftJson(programs: [draftProgramJson()]);
      server.putResponses.add(conflict);
      await _open(tester, server, height: tall);
      await _tap(tester, programLine());
      await _tap(tester, find.bySemanticsLabel('입질 없는 미용, 5회차'));
      server.record = linkedElsewhere();

      await _tap(tester, _button(AppStrings.save));

      expect(server.puts, hasLength(2));
      expect((server.puts.last['training'] as Map)['program_id'], 31);
      expect(find.text(AppStrings.recordProgramLinkedElsewhere), findsNothing);
    });

    testWidgets('프로그램이 사라져 저장이 막히면 알리고 적던 것은 남는다', (tester) async {
      final server = _Server(record: savedWithTraining());
      server.putResponses.add(
        const FakeResponse(
          statusCode: 422,
          data: {'code': 'TRAINING_REF_INVALID', 'message': 'x'},
        ),
      );
      final (_, closed) = await _open(tester, server, height: tall);
      await tester.enterText(_field('training-goal'), '적던 목표');

      await _tap(tester, _button(AppStrings.save));

      expect(find.textContaining('프로그램이나 항목을 찾을 수 없어요'), findsOneWidget);
      expect(_text(tester, 'training-goal'), '적던 목표');
      expect(closed.closed, isFalse);
    });

    testWidgets('보호자만의 방문에는 교육 줄이 없고 초안을 읽지 않는다 — 매장 칸이 없으면 요청은 예전과 같다', (
      tester,
    ) async {
      final server = _Server(ownerOnly: true);
      await _open(tester, server, height: tall);

      expect(closedRow(), findsNothing);
      expect(server.formReads, 1, reason: '미용 부분의 매장 칸을 보려고 양식은 읽는다');
      expect(server.draftReads, 0);
      await _tap(tester, _button(AppStrings.save));
      expect(server.puts.single.containsKey('training'), isFalse);
      expect(server.puts.single.containsKey('field_values'), isFalse);
    });

    testWidgets('보호자만의 방문에도 미용 부분의 매장 칸을 적고 저장에는 field_values 만 실린다', (
      tester,
    ) async {
      final server = _Server(ownerOnly: true)
        ..trainingForm = formWith(
          grooming: [recordFieldJson(id: 7, label: '쓴 샴푸', kind: 'text')],
        );
      await _open(tester, server, height: tall);

      expect(closedRow(), findsNothing);
      expect(find.byType(RecordTrainingSection), findsNothing);
      expect(_field('field-7'), findsOneWidget);
      await tester.enterText(_field('field-7'), '순한 샴푸');
      await _tap(tester, _button(AppStrings.save));

      expect(server.puts.single['field_values'], [
        {'field_id': 7, 'text': '순한 샴푸'},
      ]);
      expect(server.puts.single.containsKey('training'), isFalse);
      expect(server.draftReads, 0);
    });

    testWidgets('오늘의 목표를 끈 매장은 초안의 목표를 넣지 않는다 — 칸이 없고 저장의 goal 이 null 이다', (
      tester,
    ) async {
      final server = _Server()
        ..trainingForm = formWith(hide: {'goal'})
        ..trainingDraft = trainingDraftJson(goal: '앉아 기다리기');
      await _open(tester, server, height: tall);

      await _tap(tester, closedRow());
      expect(_field('training-goal'), findsNothing);
      await _tap(tester, chip('매트'));
      await _tap(tester, _button(AppStrings.save));

      expect(trainingOf(server)['goal'], isNull);
      expect(trainingOf(server)['activity_ids'], [1]);
    });

    testWidgets('교육 메뉴로 열린 채 시작해도 끈 목표에는 초안의 목표를 넣지 않는다', (tester) async {
      final server = _Server(trainingMenu: true)
        ..trainingForm = formWith(hide: {'goal'})
        ..trainingDraft = trainingDraftJson(goal: '앉아 기다리기');
      await _open(tester, server, height: tall);

      expect(closedRow(), findsNothing);
      await _tap(tester, chip('매트'));
      await _tap(tester, _button(AppStrings.save));

      expect(trainingOf(server)['goal'], isNull);
    });

    testWidgets('긴장 정도를 끈 매장은 상황의 가장 큰 수를 그날 전체로 보내지 않는다', (tester) async {
      final server = _Server()..trainingForm = formWith(hide: {'tension'});
      await _open(tester, server, height: tall);

      await _tap(tester, closedRow());
      expect(level('tension', 4), findsNothing);
      await _tap(tester, chip('드라이'));
      await _tap(tester, level('12', 4));
      await _tap(tester, _button(AppStrings.save));

      expect(trainingOf(server)['tension'], isNull);
      expect(trainingOf(server)['reactions'], [
        {'option_id': 12, 'level': 4},
      ]);
    });

    testWidgets('긴장 정도를 꺼도 저장된 그날 전체의 수는 그대로 다시 싣는다', (tester) async {
      final server = _Server(
        record: savedWithTraining(
          reactions: [
            {'option_id': 12, 'label': '드라이', 'level': 3},
          ],
          tension: 5,
        ),
      )..trainingForm = formWith(hide: {'tension'});
      await _open(tester, server, height: tall);

      await tester.enterText(_field('careNote'), '고친 메모');
      await _tap(tester, _button(AppStrings.save));

      expect(trainingOf(server)['tension'], 5);
    });

    testWidgets('교육 글 칸의 마이크를 누르면 듣던 케어 메모가 끝난다', (tester) async {
      final server = _Server(record: savedWithTraining());
      final (app, _) = await _open(tester, server, height: tall);

      await _tapMic(tester, AppStrings.careNoteLabel);
      expect(_listening(tester, AppStrings.careNoteLabel), isTrue);
      await _tapMic(tester, AppStrings.trainingGoalLabel);

      expect(_listening(tester, AppStrings.careNoteLabel), isFalse);
      expect(_listening(tester, AppStrings.trainingGoalLabel), isTrue);
      app.setup.speech.emitFinal('앉아');
      await tester.pump();
      expect(_text(tester, 'training-goal'), '목줄 당기지 않기앉아');
      await _tapMic(tester, AppStrings.trainingGoalLabel);
    });

    testWidgets('교육 부분을 빼면 듣던 교육 칸이 끝난다', (tester) async {
      final server = _Server(record: savedWithTraining());
      final (app, _) = await _open(tester, server, height: tall);

      await _tapMic(tester, AppStrings.trainingNoteLabel);
      expect(_listening(tester, AppStrings.trainingNoteLabel), isTrue);
      final before = app.setup.speech.cancels;
      await tester.tap(find.bySemanticsLabel(AppStrings.trainingRemove));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      // 시트가 뜨는 동안 듣던 칸이 아직 듣는 중이다 — 확인을 누르면 cancel 한다.
      await tester.tap(_button(AppStrings.trainingRemoveConfirm));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(closedRow(), findsOneWidget);
      expect(app.setup.speech.cancels, greaterThan(before));
      await settle(tester);
    });

    testWidgets('기록 화면에서 만든 프로그램이 곧바로 이어지고 저장에 실린다', (tester) async {
      final server = _Server();
      await _open(tester, server, height: tall);
      await _tap(tester, closedRow());
      final draftReads = server.draftReads;

      await _tap(tester, find.text(AppStrings.programCreateShort));
      await tester.enterText(_field('program-create-name'), '산책 교정');
      // 다시 읽는 초안은 붙잡아 둔다 — 초안이 오기 전에도 이름이 보여야 한다.
      server.draftGate = Completer<FakeResponse>();
      await _tap(tester, _button(AppStrings.programCreateSubmit));

      expect(server.programPosts.single, {
        'name': '산책 교정',
        'attach_past': true,
      });
      expect(find.text(AppStrings.programCreate), findsNothing);
      expect(find.text('산책 교정'), findsOneWidget);
      expect(server.draftReads, draftReads + 1, reason: '만들면 초안을 한 번 더 읽는다');

      server.draftGate!.complete(
        FakeResponse(
          statusCode: 200,
          data: trainingDraftJson(
            programs: [
              draftProgramJson(id: 40, title: '산책 교정', nextSessionNo: 1),
            ],
          ),
        ),
      );
      await settle(tester);
      expect(find.bySemanticsLabel('산책 교정, 1회차'), findsOneWidget);

      await _tap(tester, _button(AppStrings.save));
      expect(trainingOf(server)['program_id'], 40);
    });

    testWidgets('만들기가 실패하면 시트에 까닭이 보이고 적던 것은 그대로다', (tester) async {
      final server = _Server()
        ..programResponse = const FakeResponse(
          statusCode: 422,
          data: {'code': 'PET_PASSED_AWAY', 'message': 'x'},
        );
      await _open(tester, server, height: tall);
      await _tap(tester, closedRow());
      await _tap(tester, chip('매트'));
      await tester.enterText(_field('training-goal'), '적던 목표');

      await _tap(tester, find.text(AppStrings.programCreateShort));
      await _tap(tester, _button(AppStrings.programCreateSubmit));

      expect(server.programPosts, hasLength(1));
      expect(find.text('쉬는 아이예요. 먼저 되돌려 주세요.'), findsOneWidget);
      expect(
        find.text(AppStrings.programCreate),
        findsOneWidget,
        reason: '시트가 남는다',
      );

      // 시트 밖을 눌러 내린다.
      await tester.tapAt(const Offset(195, 20));
      await settle(tester);

      expect(find.text(AppStrings.programCreate), findsNothing);
      expect(chipPicked(tester, '매트'), isTrue);
      expect(_text(tester, 'training-goal'), '적던 목표');
      expect(find.text(AppStrings.programCreateShort), findsOneWidget);
      await _tap(tester, _button(AppStrings.save));
      expect(trainingOf(server)['program_id'], isNull);
      expect(trainingOf(server)['activity_ids'], [1]);
      expect(trainingOf(server)['goal'], '적던 목표');
    });

    testWidgets('이어진 프로그램은 프로그램 보기로 프로그램 화면에 간다', (tester) async {
      final server = _Server()
        ..trainingDraft = trainingDraftJson(
          programs: [draftProgramJson()],
          programId: 31,
        );
      final (_, closed) = await _open(tester, server, height: tall);
      await _tap(tester, closedRow());
      await tester.enterText(_field('training-goal'), '적던 목표');

      await _tap(tester, find.bySemanticsLabel('입질 없는 미용, 5회차'));
      await _tap(tester, find.text(AppStrings.programView));

      expect(find.byType(ProgramScreen), findsOneWidget);
      expect(server.programReads, 1);

      await _tap(
        tester,
        find.descendant(
          of: find.byType(ProgramScreen),
          matching: find.byType(AppBackButton),
        ),
      );
      expect(find.byType(ProgramScreen), findsNothing);
      expect(closed.closed, isFalse);
      expect(_text(tester, 'training-goal'), '적던 목표');
      expect(find.bySemanticsLabel('입질 없는 미용, 5회차'), findsOneWidget);
    });

    testWidgets('프로그램 보기로 연 프로그램을 지우고 돌아오면 이음이 풀리고 저장에 program_id 가 없다', (
      tester,
    ) async {
      final server = _Server();
      await _open(tester, server, height: tall);
      await _tap(tester, closedRow());
      await _tap(tester, find.text(AppStrings.programCreateShort));
      await tester.enterText(_field('program-create-name'), '산책 교정');
      await _tap(tester, _button(AppStrings.programCreateSubmit));
      expect(find.text('산책 교정'), findsOneWidget);

      await _tap(tester, find.text('산책 교정'));
      await _tap(tester, find.text(AppStrings.programView));
      expect(find.byType(ProgramScreen), findsOneWidget);
      await _tap(tester, find.bySemanticsLabel(AppStrings.more));
      await _tap(tester, find.text(AppStrings.programDelete));
      await _tap(tester, _button(AppStrings.programDelete));

      expect(server.programDeletes, 1);
      expect(find.byType(ProgramScreen), findsNothing);
      expect(find.text('산책 교정'), findsNothing);
      await _tap(tester, _button(AppStrings.save));
      expect(trainingOf(server)['program_id'], isNull);
    });

    group('프로그램 보기에서 돌아오면 초안을 다시 읽는다', () {
      final programBack = find.descendant(
        of: find.byType(ProgramScreen),
        matching: find.byType(AppBackButton),
      );
      Finder sectionText(String text) => find.descendant(
        of: find.byType(RecordTrainingSection),
        matching: find.text(text),
      );

      /// 초안이 31 에 이어 둔 채 교육 부분을 열고, 고르기 시트의 프로그램 보기로 31 의 화면을 연다.
      Future<void> openLinked(WidgetTester tester, _Server server) async {
        await _open(tester, server, height: tall);
        if (closedRow().evaluate().isNotEmpty) await _tap(tester, closedRow());
        await _tap(tester, programLine());
        await _tap(tester, find.text(AppStrings.programView));
        expect(find.byType(ProgramScreen), findsOneWidget);
      }

      testWidgets('이어 둔 프로그램을 끝내고 돌아오면 이음이 풀리고 저장에 program_id 가 없다', (
        tester,
      ) async {
        final server = _Server()
          ..trainingDraft = trainingDraftJson(
            programs: [draftProgramJson()],
            programId: 31,
          );
        await openLinked(tester, server);
        final reads = server.draftReads;

        // 끝내면 초안의 진행 중 목록에서 빠진다(다른 진행 중 프로그램 32 는 남는다).
        server.trainingDraft = trainingDraftJson(
          programs: [
            draftProgramJson(id: 32, title: '산책 교육', nextSessionNo: 2),
          ],
        );
        await _tap(tester, _button(AppStrings.programEnd));
        await _tap(tester, _button(AppStrings.programEnd).last);
        expect(server.programPuts.single['ended'], isTrue);
        await _tap(tester, programBack);

        expect(find.byType(ProgramScreen), findsNothing);
        expect(server.draftReads, greaterThan(reads));
        expect(find.descendant(of: find.byType(RecordTrainingSection), matching: find.bySemanticsLabel('입질 없는 미용, 5회차')), findsNothing);
        expect(sectionText(AppStrings.trainingProgramNone), findsOneWidget);
        await _tap(tester, _button(AppStrings.save));
        expect(trainingOf(server)['program_id'], isNull);
      });

      testWidgets('저장된 기록의 프로그램은 끝냈어도 풀지 않는다', (tester) async {
        final server = _Server(
          record: savedWithTraining(programId: 31, programTitle: '입질 없는 미용'),
        )..trainingDraft = trainingDraftJson(programs: [draftProgramJson()]);
        await openLinked(tester, server);

        server.trainingDraft = trainingDraftJson();
        await _tap(tester, _button(AppStrings.programEnd));
        await _tap(tester, _button(AppStrings.programEnd).last);
        await _tap(tester, programBack);

        expect(sectionText(AppStrings.trainingProgramNone), findsNothing);
        await _tap(tester, _button(AppStrings.save));
        expect(trainingOf(server)['program_id'], 31);
      });

      testWidgets('없는 프로그램이라 [돌아가기]로 닫혀도 초안에 없으면 이음을 푼다', (tester) async {
        final server = _Server()
          ..trainingDraft = trainingDraftJson(
            programs: [
              draftProgramJson(),
              draftProgramJson(id: 32, title: '산책 교육', nextSessionNo: 2),
            ],
            programId: 31,
          )
          ..programRead = const FakeResponse(
            statusCode: 404,
            data: {'code': 'PROGRAM_NOT_FOUND', 'message': 'x'},
          );
        await openLinked(tester, server);

        // 다른 기기에서 지웠다.
        server.trainingDraft = trainingDraftJson(
          programs: [
            draftProgramJson(id: 32, title: '산책 교육', nextSessionNo: 2),
          ],
        );
        await _tap(tester, _button(AppStrings.goBack));

        expect(find.byType(ProgramScreen), findsNothing);
        expect(sectionText(AppStrings.trainingProgramNone), findsOneWidget);
        await _tap(tester, _button(AppStrings.save));
        expect(trainingOf(server)['program_id'], isNull);
      });

      testWidgets('돌아온 뒤 초안을 다시 읽지 못하면 이음은 그대로다', (tester) async {
        final server = _Server()
          ..trainingDraft = trainingDraftJson(
            programs: [draftProgramJson()],
            programId: 31,
          );
        await openLinked(tester, server);

        server.draftResponse = const FakeResponse(statusCode: 500, data: 'x');
        await _tap(tester, programBack);

        expect(find.byType(ProgramScreen), findsNothing);
        expect(find.descendant(of: find.byType(RecordTrainingSection), matching: find.bySemanticsLabel('입질 없는 미용, 5회차')), findsOneWidget);
        await _tap(tester, _button(AppStrings.save));
        expect(trainingOf(server)['program_id'], 31);
      });
    });

    group('초안을 모르면 이어진 것이 있어도 먼저 초안을 읽는다', () {
      Map<String, dynamic> linkedRecord() =>
          savedWithTraining(programId: 31, programTitle: '입질 없는 미용');

      testWidgets('다시 읽기가 되면 다른 진행 중 프로그램까지 있는 고르기 시트가 뜬다', (tester) async {
        final server = _Server(record: linkedRecord())
          ..draftResponse = const FakeResponse(statusCode: 500, data: 'x');
        await _open(tester, server, height: tall);
        expect(server.draftReads, 1);
        server
          ..draftResponse = null
          ..trainingDraft = trainingDraftJson(
            programs: [
              draftProgramJson(),
              draftProgramJson(id: 32, title: '산책 교육', nextSessionNo: 2),
            ],
          );

        await _tap(tester, programLine());

        expect(server.draftReads, 2, reason: '시트를 열기 전에 초안을 다시 읽었다');
        expect(find.bySemanticsLabel('산책 교육, 2회차'), findsOneWidget);
        await _tap(tester, find.bySemanticsLabel('산책 교육, 2회차'));
        await _tap(tester, _button(AppStrings.save));
        expect(trainingOf(server)['program_id'], 32);
      });

      testWidgets('다시 읽기도 실패하면 시트 없이 스낵바만 보인다', (tester) async {
        final server = _Server(record: linkedRecord())
          ..draftResponse = const FakeResponse(statusCode: 500, data: 'x');
        await _open(tester, server, height: tall);

        await _tap(tester, programLine());

        expect(find.byType(AppSheetAction), findsNothing);
        expect(find.textContaining('잠시 문제가 생겼어요'), findsOneWidget);
        expect(server.draftReads, 2, reason: '한 번 다시 읽어 본다');
      });
    });

    testWidgets('초안을 읽지 못한 채 열린 교육 부분 — 프로그램 줄을 눌러도 만들기 시트가 뜨지 않고 알린다', (
      tester,
    ) async {
      final server = _Server(record: savedWithTraining())
        ..draftResponse = const FakeResponse(statusCode: 500, data: 'x');
      await _open(tester, server, height: tall);
      expect(_text(tester, 'training-goal'), '목줄 당기지 않기');

      await _tap(tester, programLine());

      expect(find.byType(ProgramCreateSheet), findsNothing);
      expect(server.programPosts, isEmpty);
      expect(find.textContaining('잠시 문제가 생겼어요'), findsOneWidget);
      expect(server.draftReads, 2, reason: '한 번 다시 읽어 본다');
    });

    testWidgets('처음 초안 읽기가 실패했어도 프로그램 줄을 누르면 다시 읽어 진행 중 프로그램을 고르게 한다', (
      tester,
    ) async {
      final server = _Server(record: savedWithTraining())
        ..draftResponse = const FakeResponse(statusCode: 500, data: 'x');
      await _open(tester, server, height: tall);
      server
        ..draftResponse = null
        ..trainingDraft = trainingDraftJson(programs: [draftProgramJson()]);

      await _tap(tester, programLine());

      expect(find.byType(ProgramCreateSheet), findsNothing);
      await _tap(tester, find.bySemanticsLabel('입질 없는 미용, 5회차'));
      await _tap(tester, _button(AppStrings.save));
      expect(trainingOf(server)['program_id'], 31);
    });

    testWidgets('초안을 읽는 중에 프로그램 줄을 누르면 초안을 기다려 정하고, 기다리는 동안 다시 누른 것은 받지 않는다', (
      tester,
    ) async {
      final server = _Server(record: savedWithTraining())
        ..draftGate = Completer<FakeResponse>();
      await _open(tester, server, height: tall);

      await _tap(tester, programLine());
      await _tap(tester, programLine());
      expect(find.byType(AppSheetAction), findsNothing);

      server.draftGate!.complete(
        FakeResponse(
          statusCode: 200,
          data: trainingDraftJson(programs: [draftProgramJson()]),
        ),
      );
      await settle(tester);

      expect(find.byType(ProgramCreateSheet), findsNothing);
      expect(
        find.bySemanticsLabel('입질 없는 미용, 5회차'),
        findsOneWidget,
        reason: '고르기 시트가 한 번만 떴다',
      );
      expect(server.draftReads, 1, reason: '읽는 중인 것을 기다렸다');
    });

    testWidgets('저장 중에는 프로그램 줄이 눌리지 않는다', (tester) async {
      final server = _Server()..putGate = Completer<void>();
      await _open(tester, server, height: tall);
      await _tap(tester, closedRow());

      // 저장 버튼이 도는 동안은 settle 할 수 없다 — 요청이 닿도록 1ms 만 흘린다.
      await tester.tap(_button(AppStrings.save));
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump();
      expect(server.puts, hasLength(1));
      expect(find.text(AppStrings.programCreateShort), findsOneWidget);
      await tester.tap(
        find.text(AppStrings.programCreateShort),
        warnIfMissed: false,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text(AppStrings.programCreate), findsNothing);
      expect(server.programPosts, isEmpty);
      server.putGate!.complete();
      await settle(tester);
    });

    _Server trainingServer() {
      final server = _Server(
        record: savedWithTraining(
          programId: 31,
          activities: [
            {'id': 1, 'label': '매트'},
          ],
          reactions: [
            {'option_id': 12, 'label': '드라이', 'level': 3},
          ],
          tension: 3,
        ),
      )..trainingDraft = trainingDraftJson(
          programs: [draftProgramJson()],
          programId: 31,
        );
      // 오늘의 목표는 알림장에 싣는 칸이다 — 이름표 끝의 표시가 골든에 보인다.
      for (final f in server.trainingForm['fields'] as List) {
        final m = f as Map<String, dynamic>;
        if (m['code'] == 'goal') m['report_visible'] = true;
      }
      return server;
    }

    // 좁은 폰과 큰 글자에서 넘치지 않는지(그림은 tool/shoot_text_scales.sh — test/support/scale_shots.dart).
    layoutShots('value-record-training', ScreenKeys.visitRecord, height: 2200, (tester) async {
      await _open(tester, trainingServer(), height: 2000);
    });


    testWidgets('교육 부분이 열린 기록 화면 골든', (tester) async {
      final server = trainingServer();
      await _open(tester, server, height: 2000);
      tester.view.physicalSize = const Size(390, 2000);
      await tester.pumpAndSettle();

      await expectLater(
        find.byKey(ScreenKeys.visitRecord),
        matchesGoldenFile('goldens/record_screen_training.png'),
      );
    });
  });

  // 큰 글자 그림(tool/shoot_text_scales.sh) — 보통의 flutter test 에서는 등록되지 않는다.
  scaleShots('3-record', ScreenKeys.visitRecord, (tester) async {
    final server = _Server(record: _savedRecord());
    final (app, _) = await _open(
      tester,
      server,
      completing: true,
      uploads: [_job('j1', running: true)],
    );
    await tester.runAsync(
      () => precacheImage(
        app.images.image,
        tester.element(find.byKey(ScreenKeys.visitRecord)),
      ),
    );
  });
}
