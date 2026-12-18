import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/proxy/media_images.dart';
import '../../../core/time/today_provider.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_button.dart';
import '../../../design/widgets/app_photo_pager.dart';
import '../../../l10n/app_strings.dart';
import '../../auth/state/shop_selection.dart';
import '../api/record_models.dart';
import '../api/visit_models.dart';
import '../state/photo_edits.dart';
import '../state/record_rules.dart';
import 'record_photos.dart';
import 'visit_labels.dart';
import 'visit_notifications_block.dart';
import 'visit_series_screen.dart';
import 'visit_training_card.dart';
import 'visit_detail_care_card.dart';
import 'visit_detail_checks.dart';
import 'visit_detail_info_cards.dart';
import 'visit_detail_report_cards.dart';
import 'visit_detail_status_buttons.dart';
import 'visit_detail_who_card.dart';

class VisitDetailBody extends ConsumerWidget {
  const VisitDetailBody({
    super.key,
    required this.detail,
    required this.busy,
    required this.errorText,
    required this.onAction,
    required this.onShareReport,
    required this.onUnskipReport,
  });

  final VisitDetail detail;
  final bool busy;
  final String? errorText;
  final ValueChanged<VisitAction> onAction;
  final ValueChanged<Rect> onShareReport;
  final VoidCallback onUnskipReport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visit = detail.visit;
    final record = detail.record;
    final report = detail.report;
    final media = record?.media ?? const <RecordMedia>[];
    // 기록은 미용 중·완료 방문에만 쓴다(설계 8절). 사진은 시작부터 넣는다 — 미용 중이면 전, 완료면 후.
    final recordable =
        visit.status == VisitStatus.inProgress ||
        visit.status == VisitStatus.completed;
    // 넘기기는 대표 사진부터(후 → 전 → 영상). 상세는 표시용, 영상은 포스터(설계 7.3).
    final gallery = galleryOrder(media);
    final images = ref.watch(mediaImagesProvider);
    final counts = {for (final p in MediaPhase.values) p: 0};
    // 서버의 group 은 이미 자기를 뺀 형제만 준다.
    final others = detail.group;
    final previous = detail.previousVisit;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      children: [
        AppPhotoPager(
          photos: [
            for (final m in gallery)
              AppPagerPhoto(
                image: images.of(m.displayUrl ?? m.thumbUrl),
                label: phaseLabel(m.phase),
                semanticLabel: AppStrings.openPhotoLabel(
                  phaseLabel(m.phase),
                  counts.update(m.phase, (n) => n + 1),
                ),
                video: m.kind == MediaKind.video,
                durationSeconds: m.durationSeconds,
              ),
          ],
          onTap: (i) => context.push(
            '/visits/${visit.visitId}/photos/${gallery[i].mediaId}',
          ),
          overlay: VisitWhoCard(visit: visit, marks: detail.marks),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpacing.md),
              Text(
                AppStrings.ownerLine(ownerLabel(visit.customer)),
                style: AppTypography.caption,
              ),
              if (detail.series case final series?)
                VisitSeriesRow(visitId: visit.visitId, series: series),
              if (detail.checks.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                VisitDetailChecks(detail: detail),
              ],
              if (recordable || media.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                RecordPhotoStrip(
                  visitId: visit.visitId,
                  media: [for (final m in media) FormMedia(m, m.phase)],
                  onAdd: !recordable || busy
                      ? null
                      : () => addPhotos(
                          context,
                          ref,
                          shopId: ref.read(selectedShopIdProvider)!,
                          visitId: visit.visitId,
                          phase: visit.status == VisitStatus.inProgress
                              ? MediaPhase.before
                              : MediaPhase.after,
                          attached: media,
                        ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              // 사진만 붙은 기록(대기열이 만든 것)은 적은 것이 없어 케어 카드를 숨기고 [기록 쓰기]로 보인다.
              if (!isBlankRecord(record))
                VisitCareCard(record: record!, startsAt: visit.startsAt),
              if (record != null &&
                  (record.training != null || record.fieldValues.isNotEmpty))
                VisitTrainingCard(record: record),
              if (recordable)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: AppButton(
                    label: isBlankRecord(record)
                        ? AppStrings.writeRecord
                        : AppStrings.editRecord,
                    onPressed: busy
                        ? null
                        : () => context.push('/visits/${visit.visitId}/record'),
                  ),
                ),
              // 보낸 알림장의 확인 카드는 정보 카드 맨 위다(목업 ④).
              if (report.live)
                VisitReportCard(report: report, today: ref.watch(todayProvider)),
              // 알림톡 내역(⑥-2) — 따로 읽는다. 줄이 없으면(연동 안 된 매장) 아무것도 그리지 않는다.
              VisitNotificationsBlock(
                visitKey: (
                  shopId: ref.watch(selectedShopIdProvider)!,
                  visitId: visit.visitId,
                ),
              ),
              VisitInfoCard(
                label: AppStrings.visitDateLabel,
                value:
                    '${dayLabel(visit.startsAt.wall)} ${hhmm(visit.startsAt.wall)} – ${hhmm(visit.endsAt.wall)}',
              ),
              VisitInfoCard(
                label: AppStrings.menuLabel,
                value: menusLabel(visit.menus),
              ),
              if (visit.memo != null)
                VisitInfoCard(label: AppStrings.visitMemoLabel, value: visit.memo!),
              if (visit.cancelReason != null)
                VisitInfoCard(
                  label: AppStrings.cancelReasonLabel,
                  // 모르는 사유는 지금까지처럼 고객 요청으로 보인다.
                  value: switch (visit.cancelReason!) {
                    CancelReason.shopReason => AppStrings.reasonShopReason,
                    CancelReason.customerRequest ||
                    CancelReason.unknown => AppStrings.reasonCustomerRequest,
                  },
                ),
              VisitInfoCard(
                label: AppStrings.previousVisitLabel,
                value: previous == null ? AppStrings.none : dayLabel(previous.startsAt.wall),
                end: AppStrings.noShowCount(detail.noShowCount),
              ),
              // 하루 마무리에서 "보내지 않음"으로 넘긴 방문(⑬) — 여기서 되돌린다.
              if (visit.status == VisitStatus.completed &&
                  !report.live &&
                  detail.reportSkipped)
                VisitSkippedReportCard(busy: busy, onUnskip: onUnskipReport)
              // 아직 안 보낸 완료 방문 — 기록이 있어야 보낼 수 있다(없으면 서버가 409 로 거절한다).
              else if (visit.status == VisitStatus.completed && !report.live)
                VisitInfoCard(
                  label: AppStrings.reportLabel,
                  value: record == null
                      ? AppStrings.reportNeedsRecord
                      : AppStrings.reportNotSent,
                ),
              if (others.isNotEmpty) VisitGroupCard(others: others),
              if (errorText != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(errorText!, style: AppTypography.caption),
                ),
              const SizedBox(height: AppSpacing.md),
              VisitStatusButtons(
                detail: detail,
                busy: busy,
                onAction: onAction,
                onShareReport: onShareReport,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
