import 'package:flutter/material.dart';

import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_card.dart';
import '../../../l10n/app_strings.dart';
import '../../customer/state/customer_input.dart';
import '../api/record_models.dart';
import '../api/visit_models.dart';
import 'visit_labels.dart';

/// "오늘의 케어" — 실제 메뉴와 금액, 몸무게, 케어 메모, 총액·결제 수단, 내부 메모(설계 10.1 ③).
/// 적은 칸만 보인다.
class VisitCareCard extends StatelessWidget {
  const VisitCareCard({super.key, required this.record, required this.startsAt});

  final VisitRecord record;
  final ShopTime startsAt;

  @override
  Widget build(BuildContext context) {
    final weight = record.weightKg;
    final total = record.totalAmount;
    final payment = record.paymentMethod;
    final lines = [
      for (final i in record.items)
        '${i.name} · ${AppStrings.wonText(i.amount)}',
      if (weight != null) '${AppStrings.weightLabel} ${formatWeight(weight)}',
      if (total != null || payment != null)
        [
          if (total != null)
            '${AppStrings.totalLabel} ${AppStrings.wonText(total)}',
          if (payment != null) paymentLabel(payment),
        ].join(' · '),
    ];
    // 교육 부분만 있는 기록은 이 카드에 적을 줄이 없다 — 빈 카드를 그리지 않는다.
    if (lines.isEmpty &&
        record.careNote == null &&
        record.internalNote == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: SizedBox(
        width: double.infinity,
        child: AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${AppStrings.todayCareLabel} · ${dayLabel(startsAt.wall)}',
                style: AppTypography.caption,
              ),
              const SizedBox(height: AppSpacing.xs),
              for (final line in lines) Text(line, style: AppTypography.body),
              if (record.careNote != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(record.careNote!, style: AppTypography.body),
              ],
              if (record.internalNote != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${AppStrings.internalNoteLabel} · ${record.internalNote}',
                  style: AppTypography.caption,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
