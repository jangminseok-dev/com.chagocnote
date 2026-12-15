import 'package:flutter/material.dart';

import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_card.dart';

/// 기록 화면의 구역 하나 — 카드 안에 제목 줄과 칸.
class RecordSection extends StatelessWidget {
  const RecordSection({
    super.key,
    required this.label,
    required this.child,
    this.trailing,
  });

  final String label;
  final Widget child;

  /// 제목 줄 오른쪽(마이크).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: SizedBox(
      width: double.infinity,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (trailing == null)
              Text(label, style: AppTypography.caption)
            else
              Row(
                children: [
                  Expanded(child: Text(label, style: AppTypography.caption)),
                  trailing!,
                ],
              ),
            const SizedBox(height: AppSpacing.xs),
            child,
          ],
        ),
      ),
    ),
  );
}
