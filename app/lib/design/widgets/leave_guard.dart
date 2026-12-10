import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../l10n/app_strings.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_typography.dart';
import 'app_sheet.dart';
import 'app_sheet_action.dart';

/// 저장 버튼이 있는 화면을 감싼다 — 저장하지 않은 변경이 있으면 뒤로 버튼·끝 밀기·시스템 뒤로 가기
/// 어느 것으로 나가든 같은 묻는 창을 거친다. 변경이 없으면 묻지 않는다.
///
/// 변경이 있는지는 아래의 [EditTracker] 들이 알린다(처음 값과 견준다). 화면이 스스로 아는 변경은
/// [dirty] 로 준다. 저장한 뒤 닫을 때는 `pop()` 을 그대로 부른다 — `pop()` 은 막히지 않는다
/// (막히는 것은 `maybePop()`·시스템 뒤로 가기·끝 밀기다. [AppBackButton] 은 `maybePop()` 이다).
class LeaveGuard extends StatefulWidget {
  const LeaveGuard({
    super.key,
    this.dirty = false,
    this.enabled = true,
    this.busy = false,
    required this.child,
  });

  /// 화면이 스스로 아는 변경. [EditTracker] 가 알린 것과 더한다.
  final bool dirty;

  /// 거짓이면 듣기만 하고 막지 않는다 — 여러 단계 화면의 뒤 단계(뒤로 가기가 앞 단계다).
  final bool enabled;

  /// 보내는 중 — 나가지 못하게 막고 묻지도 않는다.
  final bool busy;

  final Widget child;

  @override
  State<LeaveGuard> createState() => LeaveGuardState();
}

class LeaveGuardState extends State<LeaveGuard> {
  final _trackers = <Object, bool>{};
  bool _asking = false;

  /// 저장하지 않은 변경이 있는가.
  bool get dirty => widget.dirty || _trackers.containsValue(true);

  bool get _blocks => widget.busy || (widget.enabled && dirty);

  void _report(Object tracker, bool? dirty) {
    if (!mounted) return;
    final before = this.dirty;
    if (dirty == null) {
      _trackers.remove(tracker);
    } else {
      _trackers[tracker] = dirty;
    }
    if (before != this.dirty) setState(() {});
  }

  Future<void> _ask() async {
    if (_asking) return;
    _asking = true;
    final leave = await AppSheet.show<bool>(
      context,
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Text(
              AppStrings.formLeaveAsk,
              style: AppTypography.bodyStrong,
            ),
          ),
          AppSheetAction(
            label: AppStrings.formLeave,
            onTap: () => Navigator.of(sheet).pop(true),
          ),
          AppSheetAction(
            label: AppStrings.formLeaveStay,
            onTap: () => Navigator.of(sheet).pop(false),
          ),
        ],
      ),
    );
    _asking = false;
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_blocks,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !widget.busy && widget.enabled && dirty) _ask();
      },
      child: widget.child,
    );
  }
}

/// 적는 칸들의 처음 값을 기억해 두고, 지금 값이 그것과 다르면 위의 [LeaveGuard] 에 알린다.
/// 처음 값과 같아지면 변경이 없는 것으로 친다.
///
/// [values] 는 칸의 지금 값을 한 덩이로 돌려준다 — 글자·수·불·null 과 그것들의 List·Set·Map.
/// [watch] 는 `setState` 없이 바뀌는 것(글 칸의 컨트롤러)이다. 처음 값을 다시 잡아야 하면
/// (서버 값을 늦게 채우는 화면) `key` 를 바꿔 새로 만든다.
class EditTracker extends StatefulWidget {
  const EditTracker({
    super.key,
    this.watch,
    required this.values,
    this.child = const SizedBox.shrink(),
  });

  final Listenable? watch;
  final Object? Function() values;

  /// 감쌀 것. 화면의 모양을 흔들지 않으려면 비워 두고 형제 자리에 둔다 — `key` 를 바꿔 처음 값을
  /// 다시 잡아도 적던 칸의 포커스·스크롤이 그대로다.
  final Widget child;

  @override
  State<EditTracker> createState() => _EditTrackerState();
}

class _EditTrackerState extends State<EditTracker> {
  late final Object? _first = widget.values();
  LeaveGuardState? _guard;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _first; // 처음 값을 지금 잡는다.
    widget.watch?.addListener(_changed);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _guard = context.findAncestorStateOfType<LeaveGuardState>();
  }

  @override
  void didUpdateWidget(EditTracker old) {
    super.didUpdateWidget(old);
    if (!identical(old.watch, widget.watch)) {
      old.watch?.removeListener(_changed);
      widget.watch?.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.watch?.removeListener(_changed);
    final guard = _guard;
    if (guard != null && _dirty) {
      // 트리를 정리하는 중에는 위쪽 상태를 바꿀 수 없다.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => guard._report(this, null),
      );
    }
    super.dispose();
  }

  bool get _now => !sameValue(_first, widget.values());

  /// 글 칸이 바뀌었다 — 곧바로 알린다. 그리는 중에 바뀐 것(부모가 칸을 서버 값으로 다시 채웠다)은
  /// 이 프레임이 끝난 뒤에 알린다.
  void _changed() {
    final dirty = _now;
    if (dirty == _dirty) return;
    _dirty = dirty;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _guard?._report(this, _dirty);
      });
    } else {
      _guard?._report(this, dirty);
    }
  }

  @override
  Widget build(BuildContext context) {
    // 부모가 `setState` 로 바꾼 값(칩·스위치) — 그리는 중이라 이 프레임이 끝난 뒤에 알린다.
    final dirty = _now;
    if (dirty != _dirty) {
      _dirty = dirty;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _guard?._report(this, _dirty);
      });
    }
    return widget.child;
  }
}

/// 두 값이 같은가 — List·Set·Map 은 속까지 견준다.
bool sameValue(Object? a, Object? b) {
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!sameValue(a[i], b[i])) return false;
    }
    return true;
  }
  if (a is Set && b is Set) {
    return a.length == b.length && a.containsAll(b);
  }
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key) || !sameValue(a[key], b[key])) return false;
    }
    return true;
  }
  return a == b;
}
