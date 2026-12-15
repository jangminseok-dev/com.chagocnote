import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../design/tokens/app_spacing.dart';
import '../../../design/widgets/app_button.dart';
import '../../../l10n/app_strings.dart';
import '../api/visit_models.dart';

/// 상태에 맞는 버튼만 — 예약됨이면 [노쇼 · 취소 · 시작], 미용 중이면 [완료], 완료면 알림장
/// (보냈으면 [다시 공유], 안 보냈고 기록이 있으면 [알림장 보내기]).
class VisitStatusButtons extends StatelessWidget {
  const VisitStatusButtons({
    super.key,
    required this.detail,
    required this.busy,
    required this.onAction,
    required this.onShareReport,
  });

  final VisitDetail detail;
  final bool busy;
  final ValueChanged<VisitAction> onAction;

  /// [다시 공유] — 공유 시트가 붙을 자리(버튼의 화면 사각형, 아이패드의 말풍선)를 넘긴다.
  final ValueChanged<Rect> onShareReport;

  @override
  Widget build(BuildContext context) {
    VoidCallback? on(VisitAction action) =>
        busy ? null : () => onAction(action);
    return switch (detail.visit.status) {
      VisitStatus.reserved => Row(
        children: [
          AppButton(
            label: AppStrings.actionNoShow,
            onPressed: on(VisitAction.noShow),
          ),
          const SizedBox(width: AppSpacing.sm),
          AppButton(
            label: AppStrings.actionCancelVisit,
            onPressed: on(VisitAction.cancel),
          ),
          const Spacer(),
          AppButton(
            label: AppStrings.actionStart,
            filled: true,
            busy: busy,
            onPressed: on(VisitAction.start),
          ),
        ],
      ),
      VisitStatus.inProgress => AppButton(
        label: AppStrings.actionComplete,
        filled: true,
        busy: busy,
        onPressed: on(VisitAction.complete),
      ),
      VisitStatus.completed when detail.report.live => Builder(
        builder: (context) => AppButton(
          label: AppStrings.reportShareAgain,
          filled: true,
          onPressed: busy
              ? null
              : () {
                  final box = context.findRenderObject()! as RenderBox;
                  onShareReport(box.localToGlobal(Offset.zero) & box.size);
                },
        ),
      ),
      VisitStatus.completed when detail.record != null => AppButton(
        label: AppStrings.reportStart,
        filled: true,
        onPressed: busy
            ? null
            : () => context.push('/visits/${detail.visit.visitId}/report'),
      ),
      VisitStatus.completed ||
      VisitStatus.canceled ||
      VisitStatus.noShow ||
      VisitStatus.unknown => const SizedBox.shrink(),
    };
  }
}
