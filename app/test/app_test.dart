import 'package:chagocnote/app.dart';
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/design/bridge/glass_surface.dart';
import 'package:chagocnote/design/text_scale_limit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/customer_test_app.dart';
import 'support/visit_test_backend.dart';

/// 기기의 글자 배율을 [deviceScale] 로 두고 실제 앱 뿌리(`App`)를 띄워, 홈 화면이 받은 배율을 돌려준다.
Future<double> _scaleInApp(WidgetTester tester, double deviceScale) async {
  tester.platformDispatcher.textScaleFactorTestValue = deviceScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  useTallView(tester);
  final setup = CustomerTestSetup(VisitTestBackend().call);
  addTearDown(setup.container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: setup.container,
      child: const GlassBridge(factory: OpaqueSurfaceFactory(), child: App()),
    ),
  );
  await settle(tester);
  final home = tester.element(find.byKey(ScreenKeys.home));
  return MediaQuery.textScalerOf(home).scale(100) / 100;
}

void main() {
  test(
    'buildRoot() 이 돌려주는 ProviderScope 는 재시도를 끈다(S2) — '
    '이 줄을 지우면 실패한다',
    () {
      final root = buildRoot();

      expect(root, isA<ProviderScope>());
      final scope = root as ProviderScope;

      expect(scope.retry, isNotNull);
      expect(scope.retry!(0, Exception('복원 실패')), isNull);
    },
  );

  testWidgets('앱은 기기의 글자 배율을 1.3배까지만 따라간다 — 가장 크게(2배)로 두어도 1.3배다', (tester) async {
    expect(maxTextScale, 1.3);
    expect(await _scaleInApp(tester, 2.0), closeTo(1.3, 0.001));
  });

  testWidgets('상한 아래의 배율과 작게 보는 설정은 그대로 따라간다', (tester) async {
    expect(await _scaleInApp(tester, 1.15), closeTo(1.15, 0.001));
    // 같은 테스트에서 앱을 다시 띄운다.
    await tester.pumpWidget(const SizedBox());
    expect(await _scaleInApp(tester, 0.85), closeTo(0.85, 0.001));
  });
}
