import 'package:flutter/material.dart';

import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_card.dart';
import '../../../design/widgets/app_chip.dart';
import '../../customer/state/customer_input.dart';
import '../api/visit_marks.dart';
import '../api/visit_models.dart';
import 'visit_labels.dart';

/// 넘기기 위의 이름 카드(기준 목업) — 이름, 품종·몸무게, 상태. 목업은 글래스지만 스크롤 화면이라 불투명
/// 카드다(기반 설계 6.2, `glass_boundary_test`). 끝낸 일(알림장 보냄 …)은 상태 아래에 한 줄씩 놓는다.
class VisitWhoCard extends StatelessWidget {
  const VisitWhoCard({super.key, required this.visit, required this.marks});

  final Visit visit;

  /// 끝낸 일의 낱말(⑬ — 결제 완료·알림장 보냄 …).
  final List<VisitMark> marks;

  @override
  Widget build(BuildContext context) {
    final pet = visit.pet;
    return SizedBox(
      width: 220,
      child: AppCard(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    visitsTitle([visit]),
                    style: AppTypography.titleKo.copyWith(fontSize: 17),
                  ),
                  if (pet != null)
                    Text(
                      [pet.breed, formatWeight(pet.weightKg)].join(', '),
                      style: AppTypography.caption,
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                AppChip(label: statusLabel(visit.status)),
                if (marks.isNotEmpty) const SizedBox(height: AppSpacing.xs),
                for (final m in marks) Text(markLabel(m), style: AppTypography.caption),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
