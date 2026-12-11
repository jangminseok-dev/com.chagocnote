import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
///
/// 뒤로 가기로 치지 않는 손짓:
/// - [BackSwipeExempt] 로 표시한 자리(서명 칸)에서 시작한 것 — 획이다.
/// - 가로로 넘기는 칸(사진 넘기기·날짜 줄 같은 가로 스크롤) 위에서 시작한 것 — 그 칸이 먼저 가져간다.
/// - 세로로 먼저 움직인 것 — 스크롤이다. 뒤늦게 오른쪽으로 휘어도 치지 않는다.
class BlockedBackSwipe extends StatefulWidget {
  const BlockedBackSwipe({required this.child, super.key});

  final Widget child;

  /// 손짓이 시작돼야 하는 왼쪽 끝의 폭. 플랫폼의 뒤로 가기 제스처(`CupertinoPageRoute` 의
  /// `_kBackGestureWidth`)와 같은 20 이다 — 막히지 않은 화면과 같은 자리에서 같은 손짓이 듣게.
  static const edgeWidth = 20.0;

  /// 방향을 정하는 거리. 이만큼 움직였을 때 세로가 더 크면 스크롤로 보고 버린다. 프레임워크가 끌기를
  /// 알아보는 거리(`kTouchSlop`)와 같은 18 이다 — 목록이 굴러가기 시작하는 바로 그때 정한다.
  static const decideDistance = 18.0;

  /// 이만큼 오른쪽으로 밀고 손을 떼야 뒤로 가기로 본다. 누르는 자리의 가장 작은 크기(48)와 같다 —
  /// 끝을 스치기만 한 손(젖은 손, 기기를 쥔 손바닥)은 넘지 못하고, 일부러 민 손짓은 엄지 한 마디로
  /// 넘는다. 막힌 화면은 손가락을 따라오지 않으므로 화면의 반까지 밀게 하지는 않는다.
  static const minDrag = 48.0;

  @override
  State<BlockedBackSwipe> createState() => _BlockedBackSwipeState();
}

class _BlockedBackSwipeState extends State<BlockedBackSwipe> {
  int? _pointer;
  Offset _start = Offset.zero;
  bool _decided = false;

  void _down(PointerDownEvent event) {
    if (_pointer != null) return;
    if (Theme.of(context).platform != TargetPlatform.iOS) return;
    final edge =
        MediaQuery.paddingOf(context).left + BlockedBackSwipe.edgeWidth;
    if (event.position.dx > edge) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isCurrent) return;
    if (route.popDisposition != RoutePopDisposition.doNotPop) return;
    if (_startsOnExempt(event)) return;
    _pointer = event.pointer;
    _start = event.position;
    _decided = false;
  }

  /// 누른 자리 아래에 [BackSwipeExempt] 나 가로로 굴러가는 칸이 있는가.
  bool _startsOnExempt(PointerDownEvent event) {
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(
      result,
      event.position,
      event.viewId,
    );
    for (final entry in result.path) {
      final target = entry.target;
      if (target is RenderMetaData &&
          target.metaData == BackSwipeExempt._mark) {
        return true;
      }
      if (target is RenderViewportBase && target.axis == Axis.horizontal) {
        return true;
      }
    }
    return false;
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer != _pointer || _decided) return;
    final moved = event.position - _start;
    if (moved.distance < BlockedBackSwipe.decideDistance) return;
    _decided = true;
    // 세로가 더 크거나 왼쪽으로 갔으면 뒤로 가기가 아니다.
    if (moved.dx <= 0 || moved.dy.abs() > moved.dx) _pointer = null;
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
      onPointerMove: _move,
      onPointerUp: _up,
      onPointerCancel: _cancel,
      child: widget.child,
    );
  }
}

/// 이 자리에서 시작한 손짓은 [BlockedBackSwipe] 가 뒤로 가기로 치지 않는다 — 서명 칸처럼 끝에서 끝까지
/// 긋는 자리를 감싼다. 칸이 화면 왼쪽 끝에 닿아 있으면 그 높이에서는 끝 밀기가 듣지 않는다.
class BackSwipeExempt extends StatelessWidget {
  const BackSwipeExempt({required this.child, super.key});

  static const _mark = Object();

  final Widget child;

  @override
  Widget build(BuildContext context) => MetaData(
    metaData: _mark,
    behavior: HitTestBehavior.translucent,
    child: child,
  );
}
