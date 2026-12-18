import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../tokens/app_spacing.dart';

/// 종류가 다른 두 값을 양 끝에 놓은 줄("전체 미용 ……… 55,000원").
/// 둘이 한 줄에 들어가지 않을 때만 [end] 가 아랫줄의 오른쪽 끝으로 간다.
/// [centered] 면 한 줄일 때 둘의 가운데 높이를 맞춘다(글과 단추처럼 높이가 다를 때).
class AppEndLine extends MultiChildRenderObjectWidget {
  AppEndLine({super.key, required Widget start, required Widget end, this.centered = false})
    : super(children: [start, end]);

  final bool centered;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderEndLine(centered);

  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) =>
      (renderObject as _RenderEndLine).centered = centered;
}

class _EndLineParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderEndLine extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _EndLineParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _EndLineParentData> {
  _RenderEndLine(this._centered);

  static const _gap = AppSpacing.md;

  bool _centered;
  set centered(bool value) {
    if (value == _centered) return;
    _centered = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _EndLineParentData) child.parentData = _EndLineParentData();
  }

  bool _fits(double start, double end, double width) => start + _gap + end <= width + precisionErrorTolerance;

  /// 두 아이의 크기와 한 줄에 들어가는지, 그리고 이 줄의 크기.
  (Size start, Size end, bool oneLine, Size size) _measure(BoxConstraints constraints, ChildLayouter layoutChild) {
    final loose = BoxConstraints(maxWidth: constraints.maxWidth);
    final start = layoutChild(firstChild!, loose);
    final end = layoutChild(lastChild!, loose);
    final oneLine = _fits(start.width, end.width, constraints.maxWidth);
    final size = Size(
      constraints.hasBoundedWidth ? constraints.maxWidth : start.width + _gap + end.width,
      oneLine ? math.max(start.height, end.height) : start.height + end.height,
    );
    return (start, end, oneLine, constraints.constrain(size));
  }

  @override
  void performLayout() {
    final (start, end, oneLine, size) = _measure(constraints, ChildLayoutHelper.layoutChild);
    this.size = size;
    double top(Size child) => oneLine && _centered ? (size.height - child.height) / 2 : 0;
    (firstChild!.parentData! as _EndLineParentData).offset = Offset(0, top(start));
    (lastChild!.parentData! as _EndLineParentData).offset = Offset(
      size.width - end.width,
      oneLine ? top(end) : start.height,
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _measure(constraints, ChildLayoutHelper.dryLayoutChild).$4;

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    firstChild!.getMinIntrinsicWidth(double.infinity),
    lastChild!.getMinIntrinsicWidth(double.infinity),
  );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      firstChild!.getMaxIntrinsicWidth(double.infinity) + _gap + lastChild!.getMaxIntrinsicWidth(double.infinity);

  double _heightFor(double width, double Function(RenderBox child, double width) heightOf) {
    final start = math.min(firstChild!.getMaxIntrinsicWidth(double.infinity), width);
    final end = math.min(lastChild!.getMaxIntrinsicWidth(double.infinity), width);
    final (a, b) = (heightOf(firstChild!, start), heightOf(lastChild!, end));
    return _fits(start, end, width) ? math.max(a, b) : a + b;
  }

  @override
  double computeMinIntrinsicHeight(double width) => _heightFor(width, (child, w) => child.getMinIntrinsicHeight(w));

  @override
  double computeMaxIntrinsicHeight(double width) => _heightFor(width, (child, w) => child.getMaxIntrinsicHeight(w));

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);
}
