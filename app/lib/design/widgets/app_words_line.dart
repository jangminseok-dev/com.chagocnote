import 'package:flutter/widgets.dart';

import '../tokens/app_spacing.dart';
import '../tokens/app_typography.dart';

/// 개수 요약처럼 짧은 값 여럿을 기호 없이 간격만 두고 놓은 줄("5마리  완료 3  미용 중 1").
/// 첫 값만 크게 하려면 [leadStyle] 을 준다. 자리가 모자라면 값 사이에서 줄이 바뀐다.
/// 화면 읽기는 쉼표로 이어 한 번에 읽는다.
class AppWordsLine extends StatelessWidget {
  const AppWordsLine(
    this.words, {
    super.key,
    this.style = AppTypography.caption,
    this.leadStyle,
    this.alignment = WrapAlignment.start,
  });

  final List<String> words;
  final TextStyle style;
  final TextStyle? leadStyle;

  /// 줄 안에서 값들을 어디에 모을지(가운데 놓인 글 아래라면 [WrapAlignment.center]).
  final WrapAlignment alignment;

  @override
  Widget build(BuildContext context) {
    final lead = leadStyle ?? style;
    return Semantics(
      label: words.join(', '),
      child: ExcludeSemantics(
        child: Wrap(
          alignment: alignment,
          spacing: AppSpacing.md,
          children: [
            for (var i = 0; i < words.length; i++)
              Text(words[i], style: i == 0 ? lead : style.onLineOf(lead)),
          ],
        ),
      ),
    );
  }
}
