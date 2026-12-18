import 'dart:async';

import 'package:chagocnote/core/router/app_router.dart';
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/core/time/today_provider.dart';
import 'package:chagocnote/design/widgets/app_button.dart';
import 'package:chagocnote/design/widgets/app_error_banner.dart';
import 'package:chagocnote/design/widgets/app_error_retry.dart';
import 'package:chagocnote/design/widgets/app_switch.dart';
import 'package:chagocnote/features/visit/api/program_models.dart';
import 'package:chagocnote/features/visit/screens/program_edit_screen.dart';
import 'package:chagocnote/features/visit/screens/program_screen.dart';
import 'package:chagocnote/features/visit/screens/program_sheets.dart';
import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/customer_test_app.dart';
import '../../../support/fake_http_client_adapter.dart';
import '../../../support/leave_guard_checks.dart';
import '../../../support/visit_fixtures.dart';
import '../../../support/visit_test_backend.dart';
import '../../../support/scale_shots.dart';

final _today = [todayProvider.overrideWithValue(DateTime(2026, 12, 10))];

const _programPath = '/v1/shops/3/training-programs/31';
const _petProgramsPath = '/v1/shops/3/pets/11/training-programs';

/// 프로그램 31(두부의 것)을 들고 있는 가짜 서버. 고치기는 받은 값으로 프로그램을 바꿔 다음 읽기에 보인다.
class _Server {
  _Server({Map<String, dynamic>? program})
    : program = program ?? programJson() {
    backend = VisitTestBackend({
      'GET $_programPath': (o, b) {
        reads++;
        return programRead ?? FakeResponse(statusCode: 200, data: this.program);
      },
      'PUT $_programPath': (o, body) async {
        final sent = bodyOf(body);
        puts.add(sent);
        await putGate?.future;
        final reply = putReply?.call(puts.length);
        if (reply != null) return reply;
        this.program = _applied(sent);
        return FakeResponse(statusCode: 200, data: this.program);
      },
      'DELETE $_programPath': (o, b) async {
        deletes++;
        await deleteGate?.future;
        programRead = const FakeResponse(
          statusCode: 404,
          data: {'code': 'PROGRAM_NOT_FOUND', 'message': 'x'},
        );
        return const FakeResponse(statusCode: 204);
      },
      'GET $_petProgramsPath': (o, b) =>
          FakeResponse(statusCode: 200, data: programListJson(unlinkedCount: unlinked)),
      'POST $_petProgramsPath': (o, body) {
        posts.add(bodyOf(body));
        return postReply ??
            FakeResponse(
              statusCode: 201,
              data: programJson(id: 40, title: '산책 교정', name: '산책 교정'),
            );
      },
      'GET /v1/shops/3/training-form': (o, b) =>
          formReply ?? FakeResponse(statusCode: 200, data: form),
      'GET /v1/shops/3/visits/101': (o, b) =>
          FakeResponse(statusCode: 200, data: visitDetailJson()),
    });
  }

  Map<String, dynamic> program;
  Map<String, dynamic> form = trainingFormJson();
  int unlinked = 0;

  /// 정하면 프로그램 읽기가 이것으로 답한다.
  FakeResponse? programRead;

  /// 몇 번째 고치기인지 받아 다른 답을 낼 때. null 을 내면 보통대로 받는다.
  FakeResponse? Function(int n)? putReply;
  FakeResponse? postReply;
  FakeResponse? formReply;

  /// 정하면 고치기의 답이 이것이 끝날 때까지 늦는다.
  Completer<void>? putGate;

  /// 정하면 지우기의 답이 이것이 끝날 때까지 늦는다.
  Completer<void>? deleteGate;
  final puts = <Map<String, dynamic>>[];
  final posts = <Map<String, dynamic>>[];
  int deletes = 0;
  int reads = 0;
  late final VisitTestBackend backend;

  /// 서버처럼 받은 값으로 바꾼다 — 버전을 올리고, 끝내면 오늘 끝난 것이다.
  Map<String, dynamic> _applied(Map<String, dynamic> sent) {
    const labels = {11: '목욕', 12: '드라이', 13: '발톱'};
    return programJson(
      title: sent['name'] as String? ?? '교육 1',
      name: sent['name'] as String?,
      goal: sent['goal'] as String?,
      background: sent['background'] as String?,
      startedOn: sent['started_on'] as String,
      endedOn: sent['ended'] == true ? '2026-12-10' : null,
      endNote: sent['end_note'] as String?,
      version: (sent['version'] as int) + 1,
      baseline: [
        for (final r in sent['baseline'] as List)
          programReactionJson(
            optionId: (r as Map)['option_id'] as int,
            label: labels[r['option_id']] ?? '',
            level: r['level'] as int,
          ),
      ],
      progress: [
        for (final p in program['progress'] as List)
          Map<String, dynamic>.from(p as Map),
      ],
      sessions: [
        for (final s in program['sessions'] as List)
          Map<String, dynamic>.from(s as Map),
      ],
    );
  }
}

Future<(CustomerTestSetup, Closed<Object?>)> _open(
  WidgetTester tester,
  _Server server, {
  String path = '/training-programs/31',
  String role = 'owner',
  double width = 390,
  double height = 2000,
}) async {
  useTallView(tester);
  tester.view.physicalSize = Size(width, height);
  final setup = CustomerTestSetup(
    server.backend.call,
    role: role,
    overrides: _today,
  );
  addTearDown(setup.container.dispose);
  final closed = await pushOnHome<Object?>(tester, setup, path);
  return (setup, closed);
}

Finder _button(String label) =>
    find.byWidgetPredicate((w) => w is AppButton && w.label == label);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settle(tester);
}

Future<void> _more(WidgetTester tester) =>
    _tap(tester, find.bySemanticsLabel(AppStrings.more));

void main() {
  group('프로그램 화면', () {
    testWidgets('제목·진행 중·목표·시작할 때의 상태가 보인다', (tester) async {
      await _open(
        tester,
        _Server(
          program: programJson(goal: '드라이기 소리에 3분', background: '드라이기를 보면 짖어요'),
        ),
      );

      expect(find.text('입질 없는 미용'), findsOneWidget);
      expect(find.text('진행 중, 11월 1일 시작'), findsOneWidget);
      expect(find.text(AppStrings.programGoalLabel), findsOneWidget);
      expect(find.text('드라이기 소리에 3분'), findsOneWidget);
      expect(find.text(AppStrings.programBackgroundLabel), findsOneWidget);
      expect(find.text('드라이기를 보면 짖어요'), findsOneWidget);
      // 짧은 글은 접지 않는다. 둘 다 있으면 적기 줄이 없다.
      expect(find.text(AppStrings.programMore), findsNothing);
      expect(find.text(AppStrings.programFillPrompt), findsNothing);
      // 진행 중이면 맨 아래는 [끝내기] 하나다.
      expect(_button(AppStrings.programEnd), findsOneWidget);
      expect(_button(AppStrings.programReopen), findsNothing);
    });

    testWidgets('시작할 때의 상태가 세 줄을 넘으면 접혀 있고 더 보기로 편다', (tester) async {
      const long = '첫째 줄\n둘째 줄\n셋째 줄\n넷째 줄\n다섯째 줄';
      await _open(tester, _Server(program: programJson(background: long)));

      Text background() => tester.widget<Text>(find.text(long));
      expect(background().maxLines, 3);
      expect(find.text(AppStrings.programMore), findsOneWidget);

      await _tap(tester, find.text(AppStrings.programMore));
      expect(background().maxLines, isNull);
      expect(find.text(AppStrings.programLess), findsOneWidget);

      await _tap(tester, find.text(AppStrings.programLess));
      expect(background().maxLines, 3);
    });

    testWidgets('처음과 지금 — 둘이면 화살표, 하나면 수 하나다', (tester) async {
      await _open(
        tester,
        _Server(
          program: programJson(
            progress: [
              programProgressJson(optionId: 11, label: '목욕', first: 5, now: 3),
              programProgressJson(optionId: 12, label: '드라이', first: 5),
            ],
          ),
        ),
      );

      expect(find.text(AppStrings.programProgressTitle), findsOneWidget);
      expect(find.text('목욕'), findsOneWidget);
      expect(find.text('처음 5, 지금 3'), findsOneWidget);
      expect(find.text('드라이'), findsOneWidget);
      expect(find.text('처음 5'), findsOneWidget);
      // 판정하는 글이 없다.
      for (final word in ['좋아', '나빠', '나아', '줄었', '늘었']) {
        expect(find.textContaining(word), findsNothing, reason: word);
      }
    });

    testWidgets('처음과 지금이 없으면 그 묶음이 없다', (tester) async {
      await _open(tester, _Server());

      expect(find.text(AppStrings.programProgressTitle), findsNothing);
    });

    testWidgets('회차 줄 — 회차·날짜·한 것·긴장 정도가 보이고 누르면 방문 상세로 간다', (tester) async {
      final server = _Server(
        program: programJson(
          sessions: [
            programSessionJson(
              visitId: 101,
              sessionNo: 2,
              date: '2026-11-12',
              activities: ['매트', '욕조'],
              tension: 3,
              stopped: true,
              noteHead: '처음보다 덜 떨었어요',
            ),
            programSessionJson(visitId: 90, sessionNo: 1, date: '2026-11-05'),
          ],
        ),
      );
      // 칸 이름은 매장이 바꾼 이름을 쓴다.
      for (final f in server.form['fields'] as List) {
        final m = f as Map<String, dynamic>;
        if (m['code'] == 'tension') m['label'] = '떨림';
      }
      final (setup, _) = await _open(tester, server);

      expect(find.text(AppStrings.programSessionsTitle), findsOneWidget);
      // 회차는 왼쪽, 날짜는 같은 줄의 오른쪽 끝 — 화면 읽기는 이어 읽는다.
      expect(find.bySemanticsLabel(RegExp('^2회차, 11월 12일, 매트, 욕조, 떨림 3, 멈춤')), findsOneWidget);
      expect(tester.getRect(find.text('11월 12일')).left, greaterThan(tester.getRect(find.text('2회차')).right));
      // 한 것과 상태는 줄을 나눈다.
      expect(
        tester.getTopLeft(find.text('떨림 3, 멈춤')).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(find.text('매트, 욕조')).dy),
      );
      expect(find.text('처음보다 덜 떨었어요'), findsOneWidget);
      // 한 것도 수도 없는 회차는 둘째 줄이 없다.
      expect(find.bySemanticsLabel('1회차, 11월 5일'), findsOneWidget);
      final first = tester.getTopLeft(find.text('2회차'));
      final second = tester.getTopLeft(find.text('1회차'));
      expect(first.dy, lessThan(second.dy), reason: '최근 회차가 위');

      await _tap(tester, find.text('2회차'));
      expect(find.byKey(ScreenKeys.visitDetail), findsOneWidget);
      expect(setup.calls, contains('GET /v1/shops/3/visits/101'));
    });

    testWidgets('양식을 읽지 못하면 회차 줄은 기본 이름으로 보인다', (tester) async {
      final server = _Server(
        program: programJson(
          sessions: [programSessionJson(sessionNo: 1, tension: 2)],
        ),
      )..formReply = const FakeResponse(statusCode: 500, data: 'x');
      await _open(tester, server);

      expect(find.text('긴장 정도 2'), findsOneWidget);
    });

    testWidgets('회차가 없으면 빈 안내가 보인다', (tester) async {
      await _open(tester, _Server());

      expect(find.text(AppStrings.programSessionsEmpty), findsOneWidget);
      expect(find.text(AppStrings.programSessionsEmptyNote), findsOneWidget);
    });

    testWidgets('목표도 시작할 때의 상태도 없으면 적기 줄이 고치기 화면으로 간다', (tester) async {
      await _open(tester, _Server());

      expect(find.text(AppStrings.programGoalLabel), findsNothing);
      expect(find.text(AppStrings.programBackgroundLabel), findsNothing);
      await _tap(tester, find.text(AppStrings.programFillPrompt));

      expect(find.byType(ProgramEditScreen), findsOneWidget);
    });

    testWidgets('끝내기 — 까닭을 적어 끝내면 ended·end_note 가 실리고 끝남으로 보인다', (tester) async {
      final server = _Server(program: programJson(goal: '드라이기 소리에 3분'));
      await _open(tester, server);

      await _tap(tester, _button(AppStrings.programEnd));
      expect(find.text(AppStrings.programEndTitle), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('program-end-note')),
        '목표를 이뤘어요',
      );
      await _tap(tester, _button(AppStrings.programEnd).last);

      final sent = server.puts.single;
      expect(sent['ended'], isTrue);
      expect(sent['end_note'], '목표를 이뤘어요');
      expect(sent['version'], 1);
      // 바꾸지 않은 칸은 읽은 값 그대로다.
      expect(sent['goal'], '드라이기 소리에 3분');
      expect(sent['name'], '입질 없는 미용');
      expect(find.text('12월 10일 끝남'), findsOneWidget);
      expect(find.text('목표를 이뤘어요'), findsOneWidget);
      expect(_button(AppStrings.programReopen), findsOneWidget);
      expect(_button(AppStrings.programEnd), findsNothing);
    });

    testWidgets('끝내기 시트를 그냥 닫으면 보내지 않는다', (tester) async {
      final server = _Server();
      await _open(tester, server);

      await _tap(tester, _button(AppStrings.programEnd));
      await tester.tapAt(const Offset(10, 10));
      await settle(tester);

      expect(server.puts, isEmpty);
      expect(find.text(AppStrings.programEndTitle), findsNothing);
    });

    testWidgets('다시 열기 — ended 가 false 로 실린다', (tester) async {
      final server = _Server(
        program: programJson(endedOn: '2026-12-01', endNote: '이사'),
      );
      await _open(tester, server);
      expect(find.text('12월 1일 끝남'), findsOneWidget);
      expect(find.text('이사'), findsOneWidget);

      await _tap(tester, _button(AppStrings.programReopen));

      final sent = server.puts.single;
      expect(sent['ended'], isFalse);
      expect(sent['end_note'], isNull);
      expect(find.text('진행 중, 11월 1일 시작'), findsOneWidget);
      expect(_button(AppStrings.programEnd), findsOneWidget);
    });

    testWidgets('보내는 동안은 버튼이 눌리지 않는다', (tester) async {
      final server = _Server(program: programJson(endedOn: '2026-12-01'))
        ..putGate = Completer<void>();
      await _open(tester, server);

      await tester.tap(_button(AppStrings.programReopen));
      await tester.pump();
      final button = tester.widget<AppButton>(_button(AppStrings.programReopen));
      expect(button.busy, isTrue);
      expect(button.onPressed, isNull);
      await tester.tap(_button(AppStrings.programReopen));
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 1));
      expect(server.puts, hasLength(1));

      server.putGate!.complete();
      await settle(tester);
      expect(server.puts, hasLength(1));
      expect(_button(AppStrings.programEnd), findsOneWidget);
    });

    testWidgets('끝내기가 실패하면 스낵바로 알리고 그대로다', (tester) async {
      final server = _Server()
        ..putReply = (n) => const FakeResponse(
          statusCode: 404,
          data: {'code': 'PROGRAM_NOT_FOUND', 'message': 'x'},
        );
      await _open(tester, server);

      await _tap(tester, _button(AppStrings.programEnd));
      await _tap(tester, _button(AppStrings.programEnd).last);

      expect(find.text('프로그램을 찾을 수 없어요. 이미 삭제됐을 수 있어요.'), findsOneWidget);
    });

    testWidgets('지우기는 사장에게만 보이고, 묻고 지운 뒤 닫힌다', (tester) async {
      final server = _Server();
      final (_, closed) = await _open(tester, server);

      await _more(tester);
      expect(find.text(AppStrings.programEdit), findsOneWidget);
      await _tap(tester, find.text(AppStrings.programDelete));
      expect(find.text(AppStrings.programDeleteAsk), findsOneWidget);
      expect(find.text(AppStrings.programDeleteNote), findsOneWidget);
      await _tap(tester, _button(AppStrings.programDelete));

      expect(server.deletes, 1);
      expect(closed.closed, isTrue);
      expect(closed.value, isTrue, reason: '지웠다고 알리며 닫는다 — 연 화면이 이음을 푼다');
      expect(find.byType(ProgramScreen), findsNothing);
    });

    testWidgets('지운 뒤 닫히는 동안 다시 읽은 404 가 오류 띠·오류 화면으로 보이지 않는다', (tester) async {
      // 닫히는 동안을 프레임마다 보려고 전환이 있는 MaterialPageRoute 로 직접 쌓는다(이 테스트를 쓸 때는
      // 라우터의 길에 전환이 없었다 — 지금은 `screenRoute` 가 같은 전환을 준다). 지우기의 답은 붙잡아 묻는 시트가 다 닫힌 뒤에 오게 한다.
      final server = _Server()..deleteGate = Completer<void>();
      useTallView(tester);
      final setup = CustomerTestSetup(server.backend.call, overrides: _today);
      addTearDown(setup.container.dispose);
      await tester.pumpWidget(customerRouterApp(setup.container));
      await tester.pumpAndSettle();
      setup.container
          .read(routerProvider)
          .routerDelegate
          .navigatorKey
          .currentState!
          .push(
            MaterialPageRoute<void>(
              builder: (_) => const ProgramScreen(programId: 31),
            ),
          );
      await settle(tester);
      await _more(tester);
      await _tap(tester, find.text(AppStrings.programDelete));
      await tester.tap(_button(AppStrings.programDelete));
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.text(AppStrings.programDeleteAsk),
        findsNothing,
        reason: '묻는 시트가 닫혔다',
      );
      expect(find.byType(ProgramScreen), findsOneWidget);
      final before = server.reads;

      server.deleteGate!.complete();
      // 닫히는 애니메이션을 짧게 나눠 프레임마다 본다.
      var closing = 0;
      var readWhileClosing = false;
      for (var i = 0; i < 100; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final screen = find.byType(ProgramScreen);
        if (screen.evaluate().isEmpty) break;
        if (ModalRoute.of(tester.element(screen))?.isCurrent == false) {
          closing++;
          if (server.reads > before) readWhileClosing = true;
        }
        expect(
          find.descendant(of: screen, matching: find.byType(AppErrorBanner)),
          findsNothing,
          reason: '프레임 $i 에 오류 띠',
        );
        expect(
          find.descendant(of: screen, matching: find.byType(AppErrorRetry)),
          findsNothing,
          reason: '프레임 $i 에 오류 화면',
        );
      }

      expect(server.deletes, 1);
      expect(closing, greaterThan(3), reason: '닫히는 동안의 프레임을 여러 개 봐야 한다');
      expect(
        readWhileClosing,
        isTrue,
        reason: '닫히는 동안 다시 읽기(404)가 있어야 이 테스트가 뜻이 있다',
      );
      expect(find.byType(ProgramScreen), findsNothing);
    });

    testWidgets('직원의 ··· 에는 지우기가 없다', (tester) async {
      await _open(tester, _Server(), role: 'staff');

      await _more(tester);
      expect(find.text(AppStrings.programEdit), findsOneWidget);
      expect(find.text(AppStrings.programDelete), findsNothing);
    });

    testWidgets('···의 고치기는 고치기 화면으로 간다', (tester) async {
      await _open(tester, _Server());

      await _more(tester);
      await _tap(tester, find.text(AppStrings.programEdit));

      expect(find.byType(ProgramEditScreen), findsOneWidget);
    });

    testWidgets('없는 프로그램이면 돌아가기가 보인다', (tester) async {
      final server = _Server()
        ..programRead = const FakeResponse(
          statusCode: 404,
          data: {'code': 'PROGRAM_NOT_FOUND', 'message': 'x'},
        );
      await _open(tester, server);

      expect(find.text('프로그램을 찾을 수 없어요. 이미 삭제됐을 수 있어요.'), findsOneWidget);
      expect(_button(AppStrings.goBack), findsOneWidget);
      expect(find.bySemanticsLabel(AppStrings.more), findsNothing);
    });
  });

  group('고치기 화면', () {
    Future<(CustomerTestSetup, Closed<Object?>)> openEdit(
      WidgetTester tester,
      _Server server,
    ) => _open(tester, server, path: '/training-programs/31/edit');

    leaveGuardTests(
      '프로그램 고치기',
      open: (tester) async {
        await openEdit(tester, _Server());
      },
      edit: (tester) =>
          tester.enterText(find.byKey(const ValueKey('program-goal')), '적던 목표'),
      screen: find.byType(ProgramEditScreen),
      kept: find.text('적던 목표'),
    );

    testWidgets('고치기 — 이름과 처음 긴장 정도를 바꿔 저장하면 그 값이 실리고 닫힌다', (tester) async {
      final server = _Server(
        program: programJson(goal: '드라이기 소리에 3분', background: '짖어요'),
      );
      final (_, closed) = await openEdit(tester, server);

      expect(find.text('2026.11.01'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('program-name')),
        '드라이기 익숙해지기',
      );
      await _tap(tester, find.text('목욕'));
      await _tap(tester, find.byKey(const ValueKey('level-11-4')));
      await _tap(tester, _button(AppStrings.save));

      final sent = server.puts.single;
      expect(sent['name'], '드라이기 익숙해지기');
      expect(sent['baseline'], [
        {'option_id': 11, 'level': 4},
      ]);
      expect(sent['goal'], '드라이기 소리에 3분');
      expect(sent['background'], '짖어요');
      expect(sent['started_on'], '2026-11-01');
      expect(sent['ended'], isFalse);
      expect(closed.closed, isTrue);
    });

    testWidgets('고치기 — 바꾼 것이 없으면 보내지 않고 닫힌다', (tester) async {
      final server = _Server(program: programJson(goal: '드라이기 소리에 3분'));
      final (_, closed) = await openEdit(tester, server);

      await _tap(tester, _button(AppStrings.save));

      expect(server.puts, isEmpty);
      expect(closed.closed, isTrue);
    });

    testWidgets('고치기 — 409 면 다시 읽은 값 위에 바꾼 칸만 얹어 한 번 더 보낸다', (tester) async {
      final server = _Server(program: programJson(goal: '옛 목표'));
      server.putReply = (n) {
        if (n != 1) return null;
        // 그 사이 다른 기기가 목표를 고치고 끝냈다.
        server.program = programJson(
          goal: '다른 기기',
          version: 2,
          endedOn: '2026-12-09',
          endNote: '다른 기기의 까닭',
        );
        return const FakeResponse(
          statusCode: 409,
          data: {'code': 'PROGRAM_VERSION_CONFLICT', 'message': 'x'},
        );
      };
      final (_, closed) = await openEdit(tester, server);

      await tester.enterText(
        find.byKey(const ValueKey('program-name')),
        '새 이름',
      );
      await _tap(tester, _button(AppStrings.save));

      expect(server.puts, hasLength(2));
      final second = server.puts.last;
      expect(second['version'], 2);
      expect(second['name'], '새 이름');
      expect(second['goal'], '다른 기기');
      expect(second['ended'], isTrue);
      expect(second['end_note'], '다른 기기의 까닭');
      expect(closed.closed, isTrue);
    });

    testWidgets('고치기 — 두 번째도 409 면 화면에 남아 문구를 보인다', (tester) async {
      final server = _Server()
        ..putReply = (n) => const FakeResponse(
          statusCode: 409,
          data: {'code': 'PROGRAM_VERSION_CONFLICT', 'message': 'x'},
        );
      final (_, closed) = await openEdit(tester, server);

      await tester.enterText(
        find.byKey(const ValueKey('program-name')),
        '새 이름',
      );
      await _tap(tester, _button(AppStrings.save));

      expect(server.puts, hasLength(2));
      expect(closed.closed, isFalse);
      expect(
        find.text('다른 기기에서 프로그램이 먼저 바뀌었어요. 한 번 더 해 주세요.'),
        findsOneWidget,
      );
      // 적던 이름은 그대로다.
      expect(find.text('새 이름'), findsOneWidget);
    });

    testWidgets('고치기 — 시작한 날이 틀리면 문구가 보이고 보내지 않는다', (tester) async {
      final server = _Server();
      final (_, closed) = await openEdit(tester, server);

      for (final bad in ['2026.02.30', '2026.12.11', '어제']) {
        await tester.enterText(
          find.byKey(const ValueKey('program-started-on')),
          bad,
        );
        await _tap(tester, _button(AppStrings.save));
        expect(find.text(AppStrings.programStartedOnInvalid), findsOneWidget, reason: bad);
      }
      expect(server.puts, isEmpty);
      expect(closed.closed, isFalse);

      // 구분자는 무엇이든 읽는다.
      await tester.enterText(
        find.byKey(const ValueKey('program-started-on')),
        '2026-11-03',
      );
      await _tap(tester, _button(AppStrings.save));
      expect(server.puts.single['started_on'], '2026-11-03');
    });

    testWidgets('고치기 — 처음 긴장 정도 줄이 많아 시작한 날이 화면 밖이어도 틀리면 그 칸으로 굴린다', (
      tester,
    ) async {
      final server = _Server(
        program: programJson(
          baseline: [
            for (var i = 0; i < 12; i++)
              programReactionJson(optionId: 100 + i, label: '상황 $i', level: 2),
          ],
        ),
      );
      await _open(
        tester,
        server,
        path: '/training-programs/31/edit',
        height: 640,
      );
      final startedOn = find.byKey(const ValueKey('program-started-on'));
      // 폼의 세로 목록이 보이는 자리.
      Rect shown() => tester.getRect(find.byType(ListView));

      await tester.enterText(startedOn, '2026.13.40');
      // 다른 곳을 눌러 칸을 떠났다 — 화면에서 멀어지면 그 칸은 그려 두지 않는다.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      // 목록이 게으르게 그려 [저장]은 굴려 가며 찾는다.
      await tester.scrollUntilVisible(
        _button(AppStrings.save),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await _tap(tester, _button(AppStrings.save));

      expect(server.puts, isEmpty);
      final rect = tester.getRect(startedOn);
      expect(rect.top, greaterThanOrEqualTo(shown().top));
      expect(rect.bottom, lessThanOrEqualTo(shown().bottom));
      final error = tester.getRect(
        find.text(AppStrings.programStartedOnInvalid),
      );
      expect(error.bottom, lessThanOrEqualTo(shown().bottom));
    });

    testWidgets('고치기 — 고친 것이 있으면 나가기 전에 묻는다', (tester) async {
      final server = _Server();
      final (_, closed) = await openEdit(tester, server);

      await tester.enterText(
        find.byKey(const ValueKey('program-goal')),
        '새 목표',
      );
      await tester.pump();
      await _tap(tester, find.bySemanticsLabel(AppStrings.back));
      expect(find.text(AppStrings.formLeaveAsk), findsOneWidget);

      await _tap(tester, find.text(AppStrings.formLeaveStay));
      expect(closed.closed, isFalse);
      expect(find.byType(ProgramEditScreen), findsOneWidget);

      await _tap(tester, find.bySemanticsLabel(AppStrings.back));
      await _tap(tester, find.text(AppStrings.formLeave));
      expect(closed.closed, isTrue);
      expect(server.puts, isEmpty);
    });

    testWidgets('고치기 — iOS 에서 고친 것이 있으면 왼쪽 끝을 밀어도 묻는 창을 거친다', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        final server = _Server();
        final (_, closed) = await openEdit(tester, server);

        await tester.enterText(
          find.byKey(const ValueKey('program-goal')),
          '새 목표',
        );
        await tester.pump();
        await tester.dragFrom(const Offset(5, 300), const Offset(300, 0));
        await tester.pumpAndSettle();

        expect(find.text(AppStrings.formLeaveAsk), findsOneWidget);
        expect(closed.closed, isFalse);
        expect(find.byType(ProgramEditScreen), findsOneWidget);

        await _tap(tester, find.text(AppStrings.formLeaveStay));
        expect(closed.closed, isFalse);
        expect(server.puts, isEmpty);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('고치기 — iOS 에서 고친 것이 없으면 왼쪽 끝을 밀어 묻지 않고 나간다', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        final (_, closed) = await openEdit(tester, _Server());

        await tester.dragFrom(const Offset(5, 300), const Offset(300, 0));
        await tester.pumpAndSettle();

        expect(find.text(AppStrings.formLeaveAsk), findsNothing);
        expect(closed.closed, isTrue);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('고치기 — 고친 것이 없으면 묻지 않고 나간다', (tester) async {
      final (_, closed) = await openEdit(tester, _Server());

      await _tap(tester, find.bySemanticsLabel(AppStrings.back));

      expect(find.text(AppStrings.formLeaveAsk), findsNothing);
      expect(closed.closed, isTrue);
    });

    testWidgets('고치기 — 양식을 읽지 못하면 처음 긴장 정도는 싣지 않고 나머지는 저장된다', (tester) async {
      final server = _Server(
        program: programJson(
          goal: '옛 목표',
          baseline: [programReactionJson(optionId: 11, label: '목욕', level: 3)],
        ),
      )..formReply = const FakeResponse(statusCode: 500, data: 'x');
      final (_, closed) = await openEdit(tester, server);

      expect(find.text(AppStrings.programBaselineUnavailable), findsOneWidget);
      expect(find.text('목욕 3'), findsOneWidget);
      expect(find.byKey(const ValueKey('level-11-3')), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('program-goal')),
        '새 목표',
      );
      await _tap(tester, _button(AppStrings.save));

      final sent = server.puts.single;
      expect(sent['goal'], '새 목표');
      expect(sent['baseline'], [
        {'option_id': 11, 'level': 3},
      ]);
      expect(closed.closed, isTrue);
    });

    testWidgets('고치기 — 저장된 처음 긴장 정도가 칩과 칸으로 보이고 같은 수를 누르면 비운다', (tester) async {
      final server = _Server(
        program: programJson(
          baseline: [programReactionJson(optionId: 12, label: '드라이', level: 2)],
        ),
      );
      await openEdit(tester, server);

      expect(find.byKey(const ValueKey('level-12-2')), findsOneWidget);
      // 수를 비운 줄은 싣지 않는다.
      await _tap(tester, find.byKey(const ValueKey('level-12-2')));
      await _tap(tester, _button(AppStrings.save));

      expect(server.puts.single['baseline'], isEmpty);
    });
  });

  group('만들기 시트', () {
    Future<(CustomerTestSetup, Closed<TrainingProgram>)> openSheet(
      WidgetTester tester,
      _Server server,
    ) async {
      useTallView(tester, height: 900);
      final setup = CustomerTestSetup(server.backend.call, overrides: _today);
      addTearDown(setup.container.dispose);
      await tester.pumpWidget(customerRouterApp(setup.container));
      await tester.pumpAndSettle();
      final closed = Closed<TrainingProgram>();
      showProgramCreateSheet(
        tester.element(find.byKey(ScreenKeys.home)),
        shopId: 3,
        petId: 11,
      ).then(
        (value) => closed
          ..closed = true
          ..value = value,
      );
      await settle(tester);
      return (setup, closed);
    }

    testWidgets('만들기 시트 — 이름만 적어 만들고, 잇지 않은 기록이 있으면 스위치가 켜진 채 보인다', (tester) async {
      final server = _Server()..unlinked = 2;
      final (_, closed) = await openSheet(tester, server);

      expect(find.text(AppStrings.programCreate), findsOneWidget);
      expect(find.text(AppStrings.programNameNote), findsOneWidget);
      expect(find.text(AppStrings.programAttachPast(2)), findsOneWidget);
      expect(tester.widget<AppSwitch>(find.byType(AppSwitch)).value, isTrue);
      await tester.enterText(
        find.byKey(const ValueKey('program-create-name')),
        '산책 교정',
      );
      await _tap(tester, _button(AppStrings.programCreateSubmit));

      expect(server.posts.single, {'name': '산책 교정', 'attach_past': true});
      expect(closed.closed, isTrue);
      expect(closed.value?.id, 40);
      expect(find.text(AppStrings.programCreate), findsNothing);
    });

    testWidgets('만들기 시트 — 스위치를 끄면 attach_past 가 false 다', (tester) async {
      final server = _Server()..unlinked = 1;
      await openSheet(tester, server);

      await _tap(tester, find.byType(AppSwitch));
      await _tap(tester, _button(AppStrings.programCreateSubmit));

      expect(server.posts.single, {'attach_past': false});
    });

    testWidgets('만들기 시트 — 실패하면 시트가 남아 까닭을 보인다', (tester) async {
      final server = _Server()
        ..postReply = const FakeResponse(
          statusCode: 422,
          data: {'code': 'PET_PASSED_AWAY', 'message': 'x'},
        );
      final (_, closed) = await openSheet(tester, server);

      // 잇지 않은 기록이 없으면 스위치가 없고 서버의 기본대로 잇는다.
      expect(find.byType(AppSwitch), findsNothing);
      await _tap(tester, _button(AppStrings.programCreateSubmit));

      expect(server.posts.single, {'attach_past': true});
      expect(find.text('쉬는 아이예요. 먼저 되돌려 주세요.'), findsOneWidget);
      expect(find.text(AppStrings.programCreate), findsOneWidget);
      expect(closed.closed, isFalse);
    });
  });

  testWidgets('폭 320 에서 50자 이름과 30자 상황 이름이 넘치지 않는다', (tester) async {
    final title = '가' * 50;
    final situation = '나' * 30;
    final server = _Server(
      program: programJson(
        title: title,
        name: title,
        goal: '다' * 500,
        background: '라' * 2000,
        progress: [
          programProgressJson(optionId: 11, label: situation, first: 5, now: 3),
        ],
        sessions: [
          programSessionJson(
            sessionNo: 12,
            activities: ['마' * 30, '바' * 30],
            tension: 5,
            stopped: true,
            noteHead: '사' * 100,
          ),
        ],
        baseline: [programReactionJson(optionId: 11, label: situation, level: 4)],
      ),
    );
    server.form = trainingFormJson(
      situations: [
        {'id': 11, 'code': null, 'label': situation, 'position': 1, 'hidden': false},
      ],
    );
    await _open(tester, server, width: 320);
    expect(tester.takeException(), isNull);
    expect(find.text(AppStrings.programMore), findsOneWidget);

    await _more(tester);
    await _tap(tester, find.text(AppStrings.programEdit));
    expect(find.byType(ProgramEditScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  _Server filledServer() {
    final server = _Server(
      program: programJson(
        goal: '드라이기 소리에 3분 동안 편하게 있기',
        background: '드라이기를 보면 짖고 몸을 피해요.\n발톱 깎을 때 입질이 있었어요.',
        progress: [
          programProgressJson(optionId: 11, label: '목욕', first: 4, now: 2),
          programProgressJson(optionId: 12, label: '드라이', first: 5, now: 3),
          programProgressJson(optionId: 13, label: '발톱', first: 3),
        ],
        sessions: [
          programSessionJson(
            visitId: 101,
            sessionNo: 2,
            date: '2026-11-12',
            activities: ['매트', '욕조'],
            tension: 2,
            noteHead: '드라이기를 켜도 앉아 있었어요',
          ),
          programSessionJson(
            visitId: 90,
            sessionNo: 1,
            date: '2026-11-05',
            activities: ['매트'],
            tension: 4,
            stopped: true,
          ),
        ],
      ),
    );
    return server;
  }

  testWidgets('프로그램 화면 골든', (tester) async {
    final server = filledServer();
    await _open(tester, server);
    tester.view.physicalSize = const Size(390, 1100);
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(ProgramScreen),
      matchesGoldenFile('goldens/program_screen.png'),
    );
  });

  // 좁은 폰과 큰 글자에서 넘치지 않는지(그림은 tool/shoot_text_scales.sh — test/support/scale_shots.dart).
  layoutShots('value-program', ScreenKeys.home, height: 1100, target: () => find.byType(ProgramScreen), (tester) async {
    await _open(tester, filledServer());
  });
}
