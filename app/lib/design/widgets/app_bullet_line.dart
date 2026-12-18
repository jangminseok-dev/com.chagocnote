import 'package:flutter/widgets.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_typography.dart';

/// 줄 머리에 작은 점을 그린 한 줄("•  되돌릴 수 없어요"). 점은 글자가 아니라 그림이라
/// 화면 읽기는 글만 읽는다. 글이 길어 줄이 바뀌면 둘째 줄은 글의 첫 자리에 맞춘다.
class AppBulletLine extends StatelessWidget {
  const AppBulletLine(this.text, {super.key, this.style = AppTypography.body});

  final String text;
  final TextStyle style;

  static const _dot = 4.0;

  @override
  Widget build(BuildContext context) {
    // 점은 첫 줄의 가운데 높이에 놓는다.
    final lineHeight = MediaQuery.textScalerOf(context).scale(style.fontSize!) * (style.height ?? 1);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: lineHeight,
          child: Center(
            child: Container(
              width: _dot,
              height: _dot,
              decoration: BoxDecoration(color: style.color ?? AppColors.ink, shape: BoxShape.circle),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(text, style: style)),
      ],
    );
  }
}
