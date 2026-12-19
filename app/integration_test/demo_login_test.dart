// 사장님께 보여 드리기 — 시연용 매장(tool/seed_demo_shop.py)의 사장으로 로그인만 해 둔다.
// 세션은 기기의 키체인에 남으니, 뒤이어 띄우는 진짜 앱(lib/main.dart)이 로그인된 채 열린다.
// tool/demo_start.sh 가 돌린다. 흐름 22개(tool/run_flows.sh)에 넣지 않는다 — 이름이 *_flow_test.dart 가 아니다.

import 'package:chagocnote/app.dart';
import 'package:chagocnote/core/router/screen_keys.dart';
import 'package:chagocnote/design/bridge/glass_setup.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'flow_kit.dart';

const ownerName = String.fromEnvironment('OWNER');

void main() {
  binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('시연용 매장의 사장으로 로그인', timeout: const Timeout(Duration(minutes: 3)), (tester) async {
    t = tester;
    expect(ownerName, isNotEmpty, reason: '--dart-define=OWNER=<로그인 이름> 이 없다');
    await initializeGlass();
    await t.pumpWidget(buildRoot());
    final end = DateTime.now().add(const Duration(seconds: 40));
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 100));
      drain();
      if (find.byKey(ScreenKeys.login).evaluate().isNotEmpty ||
          find.byKey(ScreenKeys.home).evaluate().isNotEmpty ||
          find.byKey(ScreenKeys.shopSelect).evaluate().isNotEmpty) {
        break;
      }
    }
    // 앞서 보여 드린 매장의 세션이 남아 있으면 먼저 나간다.
    if (find.byKey(ScreenKeys.login).evaluate().isEmpty) await logout();
    await login(ownerName);
    expect(find.byKey(ScreenKeys.home), findsOneWidget);
  });
}
