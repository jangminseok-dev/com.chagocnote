import 'package:chagocnote/l10n/app_strings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'visit_test_backend.dart';

/// 저장 버튼이 있는 화면의 "나갈 때 묻기"를 한 벌로 확인한다(`LeaveGuard`).
///
/// - 고친 것 없이 나가면 묻지 않는다.
/// - 고친 뒤 뒤로 버튼·왼쪽 끝 밀기(iOS)·시스템 뒤로 가기 어느 것으로 나가든 묻는다.
/// - 머무는 쪽을 고르면 적던 것이 그대로다([kept]).
/// - 나가는 쪽을 고르면 닫힌다.
///
/// [open] 은 화면을 새로 열고(테스트마다 한 번), [edit] 는 칸 하나를 고친다. [screen] 은 그 화면이
/// 떠 있는지 보는 파인더, [kept] 는 고친 것이 남아 있는지 보는 파인더다(둘 다 이름표 파인더는 안 된다). [swipeY] 는 끝을 미는 높이 —
/// 가로로 넘기는 칸이 없는 자리(기본은 머리 줄)여야 한다. [back] 은 화면의 뒤로 버튼(기본은 이름표).
void leaveGuardTests(
  String name, {
  required Future<void> Function(WidgetTester tester) open,
  required Future<void> Function(WidgetTester tester) edit,
  required Finder screen,
  required Finder kept,
  double swipeY = 40,
  Finder Function()? back,
}) {
  // 이름표 파인더는 테스트 안에서만 만들 수 있다.
  Finder backButton() => back?.call() ?? find.bySemanticsLabel(AppStrings.back);
  final ask = find.text(AppStrings.formLeaveAsk);

  Future<void> onIos(Future<void> Function() body) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await body();
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }

  Future<void> tapBack(WidgetTester tester) async {
    await tester.tap(backButton().first);
    await settle(tester);
  }

  Future<void> swipeEdge(WidgetTester tester) async {
    await tester.dragFrom(Offset(5, swipeY), const Offset(300, 0));
    await settle(tester);
  }

  Future<void> systemBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settle(tester);
  }

  group('$name — 나갈 때 묻기', () {
    testWidgets('고친 것 없이 뒤로 버튼으로 나가면 묻지 않고 닫힌다', (tester) async {
      await onIos(() async {
        await open(tester);
        expect(screen, findsOneWidget);
        await tapBack(tester);
        expect(ask, findsNothing);
        expect(screen, findsNothing);
      });
    });

    testWidgets('고친 것 없이 왼쪽 끝을 밀면 묻지 않고 닫힌다', (tester) async {
      await onIos(() async {
        await open(tester);
        await swipeEdge(tester);
        expect(ask, findsNothing);
        expect(screen, findsNothing);
      });
    });

    for (final (how, leave) in [
      ('뒤로 버튼', tapBack),
      ('왼쪽 끝 밀기', swipeEdge),
      ('시스템 뒤로 가기', systemBack),
    ]) {
      testWidgets('고친 뒤 $how — 묻고, 머물면 적던 것이 그대로다', (tester) async {
        await onIos(() async {
          await open(tester);
          await edit(tester);
          await settle(tester);
          await leave(tester);
          expect(ask, findsOneWidget);

          await tester.tap(find.text(AppStrings.formLeaveStay));
          await settle(tester);
          expect(ask, findsNothing);
          expect(screen, findsOneWidget);
          expect(kept, findsOneWidget);
        });
      });
    }

    testWidgets('고친 뒤 나가기를 고르면 닫힌다', (tester) async {
      await onIos(() async {
        await open(tester);
        await edit(tester);
        await settle(tester);
        await tapBack(tester);
        await tester.tap(find.text(AppStrings.formLeave));
        await settle(tester);
        expect(screen, findsNothing);
      });
    });
  });
}
