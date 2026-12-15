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
/// 카드다(기반 설계 6.2, `glass_boundary_test`). 알림장을 보냈으면 상태 뒤에 "알림장 보냄"이 붙는다.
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
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    visitsTitle([visit]),
                    style: AppTypography.titleKo.copyWith(fontSize: 17),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (pet != null)
                    Text(
                      '${pet.breed} · ${formatWeight(pet.weightKg)}',
                      style: AppTypography.caption,
                    ),
                ],
              ),
            ),
            AppChip(
              label: [
                statusLabel(visit.status),
                for (final m in marks) markLabel(m),
              ].join(' · '),
            ),
          ],
        ),
      ),
    );
  }
}
