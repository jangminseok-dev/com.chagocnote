import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/error/async_body.dart';
import '../../../core/router/screen_keys.dart';
import '../../../core/time/today_provider.dart';
import '../../../design/app_theme.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_back_button.dart';
import '../../../design/widgets/app_card.dart';
import '../../../design/widgets/app_end_line.dart';
import '../../../design/widgets/pressable.dart';
import '../../../l10n/app_strings.dart';
import '../../auth/state/shop_selection.dart';
import '../api/visit_models.dart';
import '../state/repeat_rules.dart';
import '../state/visit_providers.dart';
import 'visit_labels.dart';

/// 방문 상세의 묶음 줄(⑭ 설계 3.7) — 보호자 줄 아래 `반복 예약` 과 회색 `4주마다, 6번 중 3번째`.
/// 누르면 묶음의 예약 목록이다.
class VisitSeriesRow extends StatelessWidget {
  const VisitSeriesRow({super.key, required this.visitId, required this.series});

  static const rowKey = Key('visit-series-row');

  final int visitId;
  final SeriesBrief series;

  @override
  Widget build(BuildContext context) {
    final line = seriesLine(series);
    return Pressable(
      key: rowKey,
      semanticLabel: '${AppStrings.seriesTitle}, $line',
      onTap: () => context.push('/visit-series/${series.id}?visit=$visitId'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: ExcludeSemantics(
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text(AppStrings.seriesTitle, style: AppTypography.body),
                    Text(line, style: AppTypography.caption),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, size: 20, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// 한 회차 — 같은 시각의 방문(가족)을 한 줄로.
class SeriesSlot {
  const SeriesSlot(this.visits);

  final List<Visit> visits;

  ShopTime get startsAt => visits.first.startsAt;
}

/// 묶음의 방문을 시각마다 한 줄로 묶는다(서버가 시각 차례로 준다 — 차례는 그대로).
List<SeriesSlot> seriesSlots(List<Visit> visits) {
  final byTime = <String, List<Visit>>{};
  for (final v in visits) {
    (byTime[v.startsAt.iso] ??= []).add(v);
  }
  return [for (final group in byTime.values) SeriesSlot(group)];
}

/// 한 회차의 상태 — 아이마다 같으면 그 하나, 다르면 null(아이 이름 옆에 붙인다).
String? slotStatus(SeriesSlot slot) {
  final all = {for (final v in slot.visits) v.status};
  return all.length == 1 ? statusLabel(all.single) : null;
}

/// 한 회차의 아이들 — 상태가 같으면 이름만(`두부, 보리`), 다르면 이름마다 상태(`두부 예약, 보리 취소`).
String slotNames(SeriesSlot slot) {
  final mixed = slotStatus(slot) == null;
  return [
    for (final v in slot.visits)
      if (v.pet?.name case final name?) mixed ? '$name ${statusLabel(v.status)}' : name,
  ].join(', ');
}

/// 반복 예약의 목록 `/visit-series/:seriesId?visit=` — 묶음의 회차를 시각 차례로. 지금 보던 방문의 회차는 굵게.
/// 줄을 누르면 그 방문(가족이면 지금 보던 아이의 방문, 아니면 첫 방문)이다.
class VisitSeriesScreen extends ConsumerWidget {
  const VisitSeriesScreen({super.key, required this.seriesId, this.visitId});

  final int seriesId;
  final int? visitId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shopId = ref.watch(selectedShopIdProvider) ?? 0;
    final key = (shopId: shopId, seriesId: seriesId);
    final series = ref.watch(visitSeriesProvider(key));
    return Scaffold(
      key: ScreenKeys.visitSeries,
      body: AppBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.sm),
                child: Row(
                  children: [
                    AppBackButton(),
                    SizedBox(width: AppSpacing.sm),
                    Expanded(child: Text(AppStrings.seriesTitle, style: AppTypography.titleKo)),
                  ],
                ),
              ),
              Expanded(
                child: AsyncBody<VisitSeries>(
                  value: series,
                  onRetry: () => ref.invalidate(visitSeriesProvider(key)),
                  onRefresh: () => ref.refresh(visitSeriesProvider(key).future),
                  builder: (data) {
                    final slots = seriesSlots(data.visits);
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xxl),
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: Text(
                            AppStrings.repeatValue(data.intervalWeeks, slots.length),
                            style: AppTypography.caption,
                          ),
                        ),
                        for (final slot in slots)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: _SlotRow(slot: slot, visitId: visitId),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlotRow extends ConsumerWidget {
  const _SlotRow({required this.slot, required this.visitId});

  final SeriesSlot slot;
  final int? visitId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final when = slotLabel(slot.startsAt.wall, ref.watch(todayProvider));
    final here = slot.visits.any((v) => v.visitId == visitId);
    final names = slotNames(slot);
    final status = slotStatus(slot);
    final target = slot.visits.firstWhere((v) => v.visitId == visitId, orElse: () => slot.visits.first);
    final label = [when, if (names.isNotEmpty) names, ?status, if (here) AppStrings.seriesHere].join(', ');
    return Pressable(
      semanticLabel: label,
      onTap: () => context.push('/visits/${target.visitId}'),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
        child: ExcludeSemantics(
          child: AppEndLine(
            start: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(when, style: here ? AppTypography.bodyStrong : AppTypography.body),
                if (names.isNotEmpty) Text(names, style: AppTypography.caption),
              ],
            ),
            end: Text(status ?? '', style: AppTypography.caption),
          ),
        ),
      ),
    );
  }
}
