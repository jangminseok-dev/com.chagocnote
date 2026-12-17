import 'package:flutter/widgets.dart';

import '../tokens/app_spacing.dart';
import '../tokens/app_typography.dart';

/// 이름과 그 옆에 회색으로 띄워 놓는 덧붙는 값("콩이  김민지", "김민지  5678").
/// 자리가 모자라면 덧붙는 값이 아랫줄로 간다.
class AppNameNote extends StatelessWidget {
  const AppNameNote(
    this.name,
    this.note, {
    super.key,
    this.nameStyle = AppTypography.bodyStrong,
    this.noteLabel,
  });

  final String name;
  final String? note;
  final TextStyle nameStyle;

  /// 화면 읽기가 [note] 대신 읽을 글("끝번호 5678").
  final String? noteLabel;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.sm,
    children: [
      Text(name, style: nameStyle),
      if (note case final note?)
        Text(
          note,
          style: AppTypography.caption.onLineOf(nameStyle),
          semanticsLabel: noteLabel,
        ),
    ],
  );
}
