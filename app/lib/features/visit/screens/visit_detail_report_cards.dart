import 'package:flutter/material.dart';

import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_button.dart';
import '../../../design/widgets/app_card.dart';
import '../../../design/widgets/app_end_line.dart';
import '../../../l10n/app_strings.dart';
import '../api/report_models.dart';
import 'visit_labels.dart';

/// 보낸 알림장의 확인 카드(목업 ④) — 보호자가 열었는지와 처음 연 시각, 링크 기간. 열람은 처음 연
/// 시각만 보인다(설계 2절).
class VisitReportCard extends StatelessWidget {
  const VisitReportCard({super.key, required this.report, required this.today});

  final ReportLink report;
  final DateTime today;

  /// 처음 연 시각 — 오늘이 아니면 날짜도 붙인다.
  String _at(DateTime viewed) => sameDay(viewed, today)
      ? hhmm(viewed)
      : '${dayLabel(viewed)} ${hhmm(viewed)}';

  @override
  Widget build(BuildContext context) {
    final viewed = report.firstViewedAt?.wall;
    final until = report.expiresAt?.wall;
    final period = until == null
        ? AppStrings.reportOpenForever
        : AppStrings.reportOpenUntil(until.month, until.day);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        child: Row(
          children: [
            if (viewed != null) ...[
              Container(
                width: 28,
                height: 28,
                decoration: const BoxDecoration(
                  color: AppColors.ink,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check,
                  size: 16,
                  color: AppColors.white,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (viewed == null)
                    const Text(AppStrings.reportNotViewed, style: AppTypography.bodyStrong)
                  else
                    AppEndLine(
                      start: const Text(AppStrings.reportViewed, style: AppTypography.bodyStrong),
                      end: Text(
                        _at(viewed),
                        style: AppTypography.caption.onLineOf(AppTypography.bodyStrong),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(period, style: AppTypography.caption),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 알림장을 보내지 않기로 한 방문(⑬) — 줄과 [되돌리기].
class VisitSkippedReportCard extends StatelessWidget {
  const VisitSkippedReportCard({super.key, required this.busy, required this.onUnskip});

  final bool busy;
  final VoidCallback onUnskip;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        child: Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(AppStrings.reportLabel, style: AppTypography.caption),
                  SizedBox(height: AppSpacing.xs),
                  Text(AppStrings.reportSkipped, style: AppTypography.body),
                ],
              ),
            ),
            AppButton(
              label: AppStrings.reportUnskip,
              onPressed: busy ? null : onUnskip,
            ),
          ],
        ),
      ),
    );
  }
}
