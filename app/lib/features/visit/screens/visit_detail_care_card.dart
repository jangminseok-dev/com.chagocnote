import 'package:flutter/material.dart';

import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_card.dart';
import '../../../design/widgets/app_end_line.dart';
import '../../../design/widgets/app_name_note.dart';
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
    Widget line(Widget start, String end) =>
        AppEndLine(start: start, end: Text(end, style: AppTypography.body));
    final lines = [
      for (final i in record.items)
        line(Text(i.name, style: AppTypography.body), AppStrings.wonText(i.amount)),
      if (weight != null)
        line(const Text(AppStrings.weightLabel, style: AppTypography.body), formatWeight(weight)),
      // 결제 수단은 총액의 덧붙는 값이다. 총액이 없으면 수단만 남는다.
      if (total != null)
        line(
          AppNameNote(
            AppStrings.totalLabel,
            payment == null ? null : paymentLabel(payment),
            nameStyle: AppTypography.body,
          ),
          AppStrings.wonText(total),
        )
      else if (payment != null)
        Text(paymentLabel(payment), style: AppTypography.body),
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
              AppEndLine(
                start: const Text(AppStrings.todayCareLabel, style: AppTypography.caption),
                end: Text(dayLabel(startsAt.wall), style: AppTypography.caption),
              ),
              const SizedBox(height: AppSpacing.xs),
              ...lines,
              if (record.careNote != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(record.careNote!, style: AppTypography.body),
              ],
              if (record.internalNote != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${AppStrings.internalNoteLabel}: ${record.internalNote}',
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
