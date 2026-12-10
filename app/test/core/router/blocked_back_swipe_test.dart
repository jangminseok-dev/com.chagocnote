import 'package:chagocnote/core/router/screen_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// 고친 것이 있으면 뒤로 가기를 막고 묻는 화면의 본.
class _Editor extends StatefulWidget {
  const _Editor({required this.dirty, this.extra});

  final bool dirty;
  final Widget? extra;

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  int asked = 0;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !widget.dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => asked++);
      },
      child: Scaffold(
        body: SizedBox.expand(
          child: Stack(children: [Text('고치는 화면 $asked'), ?widget.extra]),
        ),
      ),
    );
  }
}

GoRouter _router({required bool dirty, Widget? extra}) => GoRouter(
  initialLocation: '/home',
  routes: [
    entryRoute(path: '/home', builder: (_, _) => const Scaffold(body: Text('홈'))),
    screenRoute(
      path: '/edit',
      builder: (_, _) => _Editor(dirty: dirty, extra: extra),
    ),
  ],
);

Future<void> _swipe(WidgetTester tester, {double from = 5, double by = 200}) async {
  final gesture = await tester.startGesture(Offset(from, 300));
  await gesture.moveBy(Offset(by / 2, 0));
  await gesture.moveBy(Offset(by / 2, 0));
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  Future<void> open(
    WidgetTester tester, {
    required bool dirty,
    Widget? extra,
  }) async {
    final router = _router(dirty: dirty, extra: extra);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    router.push('/edit');
    await tester.pumpAndSettle();
  }

  group('iOS', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.iOS);

    testWidgets('고친 것이 있는 화면의 왼쪽 끝을 밀면 화면은 남고 묻는 길을 한 번 거친다', (tester) async {
      await open(tester, dirty: true);
      await _swipe(tester);
      expect(find.text('고치는 화면 1'), findsOneWidget);
      expect(find.text('홈'), findsNothing);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('고친 것이 없으면 플랫폼의 밀어서 뒤로 가기로 닫히고 묻지 않는다', (tester) async {
      await open(tester, dirty: false);
      await _swipe(tester, by: 600);
      expect(find.text('홈'), findsOneWidget);
      expect(find.textContaining('고치는 화면'), findsNothing);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('세로로 먼저 움직인 손짓은 뒤늦게 오른쪽으로 길게 휘어도 묻지 않는다 — 스크롤이다', (tester) async {
      await open(tester, dirty: true);
      final gesture = await tester.startGesture(const Offset(5, 300));
      await gesture.moveBy(const Offset(2, 30));
      await gesture.moveBy(const Offset(200, 10));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('고치는 화면 0'), findsOneWidget);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('표시한 자리(서명 칸)에서 시작한 획은 묻지 않고, 그 위아래의 끝에서는 묻는다', (tester) async {
      await open(tester, dirty: true, extra: const Positioned(
        left: 0,
        top: 200,
        width: 300,
        height: 100,
        child: BackSwipeExempt(child: ColoredBox(color: Color(0xFFEEEEEE))),
      ));
      final gesture = await tester.startGesture(const Offset(5, 250));
      await gesture.moveBy(const Offset(100, 0));
      await gesture.moveBy(const Offset(100, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('고치는 화면 0'), findsOneWidget);

      // 칸 밖(아래)의 끝에서는 듣는다.
      final below = await tester.startGesture(const Offset(5, 400));
      await below.moveBy(const Offset(100, 0));
      await below.moveBy(const Offset(100, 0));
      await below.up();
      await tester.pumpAndSettle();
      expect(find.textContaining('고치는 화면 0'), findsNothing);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('가로로 넘기는 칸 위에서 시작한 손짓은 묻지 않는다 — 그 칸이 가져간다', (tester) async {
      await open(tester, dirty: true, extra: Positioned(
        left: 0,
        top: 200,
        right: 0,
        height: 100,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [for (var i = 0; i < 20; i++) SizedBox(width: 100, child: Text('칸 $i'))],
        ),
      ));
      final gesture = await tester.startGesture(const Offset(5, 250));
      await gesture.moveBy(const Offset(100, 0));
      await gesture.moveBy(const Offset(100, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('고치는 화면 0'), findsOneWidget);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('끝이 아닌 곳에서 밀거나, 짧게 밀거나, 세로로 밀면 묻지 않는다', (tester) async {
      await open(tester, dirty: true);
      await _swipe(tester, from: 60);
      await _swipe(tester, by: 30);
      final gesture = await tester.startGesture(const Offset(5, 300));
      await gesture.moveBy(const Offset(60, 200));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('고치는 화면 0'), findsOneWidget);
      debugDefaultTargetPlatformOverride = null;
    });
  });

  testWidgets('안드로이드에서는 끝을 밀어도 아무 일도 없다 — 시스템 뒤로 가기는 그대로 묻는다', (tester) async {
    await open(tester, dirty: true);
    await _swipe(tester);
    expect(find.text('고치는 화면 0'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('고치는 화면 1'), findsOneWidget);
  });
}
