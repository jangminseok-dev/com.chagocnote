import 'package:flutter/widgets.dart';

import '../tokens/app_spacing.dart';

/// 종류가 다른 두 값을 양 끝에 놓은 줄("전체 미용 ……… 55,000원"). 자리가 모자라면 [end] 가 아랫줄로 간다.
class AppEndLine extends StatelessWidget {
  const AppEndLine({super.key, required this.start, required this.end});

  final Widget start;
  final Widget end;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: AppSpacing.md,
      children: [start, end],
    ),
  );
}
