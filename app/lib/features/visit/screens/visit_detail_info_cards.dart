import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_card.dart';
import '../../../design/widgets/app_chip.dart';
import '../../../design/widgets/app_end_line.dart';
import '../../../design/widgets/pressable.dart';
import '../../../l10n/app_strings.dart';
import '../api/visit_models.dart';
import 'visit_labels.dart';

class VisitInfoCard extends StatelessWidget {
  const VisitInfoCard({super.key, required this.label, required this.value, this.end});

  final String label;
  final String value;

  /// 종류가 다른 값 — 오른쪽 끝에 놓는다(지난 방문의 노쇼 횟수).
  final String? end;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: SizedBox(
        width: double.infinity,
        child: AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppTypography.caption),
              const SizedBox(height: AppSpacing.xs),
              if (end case final end?)
                AppEndLine(
                  start: Text(value, style: AppTypography.body),
                  end: Text(end, style: AppTypography.body),
                )
              else
                Text(value, style: AppTypography.body),
            ],
          ),
        ),
      ),
    );
  }
}

/// 같은 묶음의 다른 방문. 누르면 그 방문으로 화면을 바꿔 끼운다.
class VisitGroupCard extends StatelessWidget {
  const VisitGroupCard({super.key, required this.others});

  final List<Visit> others;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(AppStrings.groupLabel, style: AppTypography.caption),
            for (final v in others)
              Pressable(
                semanticLabel: visitsTitle([v]),
                onTap: () => context.pushReplacement('/visits/${v.visitId}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Row(
                    children: [
                      Text(visitsTitle([v]), style: AppTypography.bodyStrong),
                      const SizedBox(width: AppSpacing.sm),
                      AppChip(label: statusLabel(v.status)),
                      const Spacer(),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
