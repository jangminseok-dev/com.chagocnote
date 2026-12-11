import 'package:chagocnote/core/router/app_router.dart';
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/core/router/screen_page.dart';
import 'package:chagocnote/features/auth/state/session.dart';
import 'package:chagocnote/features/auth/state/session_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/fake_session_gateway.dart';

/// 들어올 때 움직이지 않는 진입 화면. 이 밖의 화면은 전부 전환이 있어야 한다.
const _entryPaths = {'/splash', '/login', '/home'};

ProviderContainer _signedIn() {
  final gateway = FakeSessionGateway()
    ..meOnRestore = const Me(
      id: 1,
      displayName: '민석',
      profileImageUrl: null,
      identities: ['apple'],
      shops: [ShopMembership(shopId: 1, shopName: 'A매장', role: 'owner')],
    );
  return ProviderContainer.test(
    retry: (retryCount, error) => null,
    overrides: [sessionGatewayProvider.overrideWithValue(gateway)],
  );
}

/// 실제 앱(`app.dart`)과 같은 구성 — `package:flutter/material.dart` 의 `MaterialApp.router`.
Widget _app(ProviderContainer container) => UncontrolledProviderScope(
  container: container,
  child: Consumer(
    builder: (context, ref, _) =>
        MaterialApp.router(routerConfig: ref.watch(routerProvider)),
  ),
);

/// 경로의 `:이름` 자리를 화면이 읽을 수 있는 값으로 채운다.
String _locationOf(String path) => path.replaceAllMapped(
  RegExp(r':(\w+)'),
  (m) => m[1] == 'date' ? '2026-10-02' : '1',
);

Map<String, String> _paramsOf(String path) => {
  for (final m in RegExp(r':(\w+)').allMatches(path))
    m[1]!: m[1] == 'date' ? '2026-10-02' : '1',
};

void main() {
  testWidgets('실제 앱 구성에서 쌓은 화면은 전환 있는 페이지이고, 닫히는 동안 여러 프레임이 걸린다', (
    tester,
  ) async {
    final container = _signedIn();
    await tester.pumpWidget(_app(container));
    await tester.pumpAndSettle();
    final router = container.read(routerProvider);

    router.push('/settings/account');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    // 들어오는 중 — 아래 화면(홈)도 아직 그려진다.
    expect(find.byKey(ScreenKeys.home), findsOneWidget);
    expect(find.byKey(ScreenKeys.settingsAccount), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.home), findsNothing);

    final pages = tester.widget<Navigator>(find.byType(Navigator)).pages;
    expect(pages.last, isA<MaterialPage<void>>());
    expect(pages.any((p) => p is NoTransitionPage), isFalse);

    router.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    // 나가는 중 — 닫히는 화면이 아직 보인다.
    expect(find.byKey(ScreenKeys.settingsAccount), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(ScreenKeys.settingsAccount), findsNothing);
  });

  testWidgets('라우터의 어느 화면 경로도 전환 없는 페이지가 아니다', (tester) async {
    final container = _signedIn();
    await tester.pumpWidget(_app(container));
    await tester.pumpAndSettle();
    final router = container.read(routerProvider);
    final context = tester.element(find.byKey(ScreenKeys.home));

    final routes = router.configuration.routes;
    // 라우터는 한 겹이다 — 겹친 경로나 셸이 생기면 이 테스트가 그것도 돌게 고친다.
    expect(routes.every((r) => r is GoRoute && r.routes.isEmpty), isTrue);
    expect(routes, isNotEmpty);

    for (final route in routes.cast<GoRoute>()) {
      final reason = route.path;
      expect(route.builder, isNull, reason: reason);
      expect(route.pageBuilder, isNotNull, reason: reason);

      final location = _locationOf(route.path);
      final page = route.pageBuilder!(
        context,
        GoRouterState(
          router.configuration,
          uri: Uri.parse(location),
          matchedLocation: location,
          fullPath: route.path,
          path: route.path,
          pathParameters: _paramsOf(route.path),
          // 초안 화면은 받은 글을 extra 로 받는다.
          extra: route.path == '/visits/draft' ? '' : null,
          pageKey: ValueKey<String>(location),
        ),
      );
      expect(page, isNot(isA<NoTransitionPage<Object?>>()), reason: reason);
      expect(page, isNot(isA<CustomTransitionPage<Object?>>()), reason: reason);

      if (_entryPaths.contains(route.path)) {
        expect(page, isA<EntryPage>(), reason: reason);
      } else {
        // 이 앱 구성에서 MaterialPage 가 실제로 움직이는지는 위의 테스트가 본다.
        expect(page, isA<MaterialPage<void>>(), reason: reason);
      }
    }
  });

  testWidgets('iOS 에서 쌓은 화면은 왼쪽 끝을 밀어 뒤로 간다', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final container = _signedIn();
      await tester.pumpWidget(_app(container));
      await tester.pumpAndSettle();
      container.read(routerProvider).push('/settings/account');
      await tester.pumpAndSettle();
      expect(find.byKey(ScreenKeys.settingsAccount), findsOneWidget);

      final gesture = await tester.startGesture(const Offset(5, 300));
      await gesture.moveBy(const Offset(100, 0));
      await gesture.moveBy(const Offset(500, 0));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.byKey(ScreenKeys.settingsAccount), findsNothing);
      expect(find.byKey(ScreenKeys.home), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('진입 화면은 들어올 때 움직이지 않는다 — 스플래시에서 홈으로 한 프레임에 바뀐다', (tester) async {
    final container = _signedIn();
    await tester.pumpWidget(_app(container));
    await tester.pumpAndSettle();
    final pages = tester.widget<Navigator>(find.byType(Navigator)).pages;
    expect(pages.single, isA<EntryPage>());
    expect(find.byKey(ScreenKeys.home), findsOneWidget);
    expect(find.byKey(ScreenKeys.splash), findsNothing);
  });
}
