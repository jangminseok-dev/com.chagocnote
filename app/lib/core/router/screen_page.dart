import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// 화면 경로 하나를 만든다 — 페이지를 [screenPage] 로 직접 정한다.
///
/// go_router 18 은 `package:material_ui` 의 `MaterialApp` 을 찾아 페이지를 고른다. 이 앱은
/// `package:flutter/material.dart` 의 `MaterialApp` 을 쓰므로 `builder:` 로 두면 모든 경로가
/// 전환 없는 페이지(`NoTransitionPage`)가 된다 — 화면이 밀려 들어오지 않고 iOS 에서 가장자리를 밀어
/// 뒤로 갈 수 없다. 그래서 라우터의 화면은 전부 이 함수(또는 [entryRoute])로 만든다
/// (`test/core/router/page_transition_test.dart` 가 지킨다).
GoRoute screenRoute({
  required String path,
  required GoRouterWidgetBuilder builder,
}) => GoRoute(
  path: path,
  pageBuilder: (context, state) => screenPage(state, builder(context, state)),
);

/// 진입 화면(스플래시·로그인·홈)의 경로 — 경로를 갈아 끼워 들어오는 자리라 들어올 때 움직이지 않는다.
/// 그 위에 쌓이는 화면의 전환(아래 화면이 살짝 밀리는 것)은 그대로 받는다.
GoRoute entryRoute({
  required String path,
  required GoRouterWidgetBuilder builder,
}) => GoRoute(
  path: path,
  pageBuilder: (context, state) => EntryPage(
    key: state.pageKey,
    name: state.name ?? state.path,
    restorationId: state.pageKey.value,
    child: builder(context, state),
  ),
);

/// 플랫폼 기본 전환이 있는 페이지. iOS 에서는 왼쪽 끝을 밀어 뒤로 간다.
Page<void> screenPage(GoRouterState state, Widget child) => MaterialPage<void>(
  key: state.pageKey,
  name: state.name ?? state.path,
  arguments: <String, String>{
    ...state.pathParameters,
    ...state.uri.queryParameters,
  },
  restorationId: state.pageKey.value,
  child: BlockedBackSwipe(child: child),
);

/// 들어오고 나갈 때 움직이지 않는 페이지. 전환의 모양은 [MaterialPage] 와 같은 것을 쓴다.
class EntryPage extends Page<void> {
  const EntryPage({
    required this.child,
    super.key,
    super.name,
    super.restorationId,
  });

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => _EntryRoute(page: this);
}

class _EntryRoute extends PageRoute<void>
    with MaterialRouteTransitionMixin<void> {
  _EntryRoute({required EntryPage page}) : super(settings: page);

  @override
  Widget buildContent(BuildContext context) => (settings as EntryPage).child;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => Duration.zero;
}

/// iOS 에서, 뒤로 가기를 막은 화면(`PopScope(canPop: false)`)의 왼쪽 끝을 밀면 시스템 뒤로 가기와
/// 같은 일을 한다 — 묻는 창을 띄우거나 앞 단계로 돌아간다.
///
/// 플랫폼의 밀어서 뒤로 가기는 막힌 화면에서 아예 움직이지 않아(`onPopInvokedWithResult` 도 부르지
/// 않는다) 사용자는 왜 안 되는지 알 수 없다. 막히지 않은 화면에서는 아무것도 하지 않는다 —
/// 제스처 경합에 끼지 않게 `Listener` 로만 본다.
class BlockedBackSwipe extends StatefulWidget {
  const BlockedBackSwipe({required this.child, super.key});

  final Widget child;

  /// 플랫폼의 뒤로 가기 제스처가 시작되는 폭과 같다.
  static const edgeWidth = 20.0;

  /// 이만큼 오른쪽으로 밀어야 뒤로 가기로 본다.
  static const minDrag = 48.0;

  @override
  State<BlockedBackSwipe> createState() => _BlockedBackSwipeState();
}

class _BlockedBackSwipeState extends State<BlockedBackSwipe> {
  int? _pointer;
  Offset _start = Offset.zero;

  void _down(PointerDownEvent event) {
    if (_pointer != null) return;
    if (Theme.of(context).platform != TargetPlatform.iOS) return;
    final edge =
        MediaQuery.paddingOf(context).left + BlockedBackSwipe.edgeWidth;
    if (event.position.dx > edge) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isCurrent) return;
    if (route.popDisposition != RoutePopDisposition.doNotPop) return;
    _pointer = event.pointer;
    _start = event.position;
  }

  void _up(PointerUpEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    final moved = event.position - _start;
    if (moved.dx < BlockedBackSwipe.minDrag || moved.dy.abs() > moved.dx) {
      return;
    }
    Navigator.of(context).maybePop();
  }

  void _cancel(PointerCancelEvent event) {
    if (event.pointer == _pointer) _pointer = null;
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _down,
      onPointerUp: _up,
      onPointerCancel: _cancel,
      child: widget.child,
    );
  }
}
