import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_card.dart';
import '../../../design/widgets/app_name_note.dart';
import '../../../l10n/app_strings.dart';
import '../../auth/state/shop_selection.dart';
import '../api/record_models.dart';
import '../api/training_models.dart';
import '../state/training_rules.dart';
import '../state/visit_providers.dart';

/// 방문 상세의 교육 줄 — 기록의 교육 부분과 매장 칸의 값(⑰). 적은 것만 보인다.
/// 양식은 기다리지 않는다: 읽기 전·실패면 기본 이름과 수만 보이고, 알리지 않는다.
/// 매장 화면이라 내부 글(교육 메모·다음에 할 것)도 보인다.
class VisitTrainingCard extends ConsumerWidget {
  const VisitTrainingCard({super.key, required this.record});

  final VisitRecord record;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shopId = ref.watch(selectedShopIdProvider);
    final formAsync = shopId == null
        ? null
        : ref.watch(trainingFormProvider(shopId));
    // 다시 읽기가 실패했을 때 `value` 는 옛 값을 들고 있다 — hasError 를 먼저 본다.
    final form = formAsync == null || formAsync.hasError
        ? null
        : formAsync.value;
    final training = record.training;

    bool shown(String code) => form == null || !form.isHidden(code);
    String name(String code, String fallback) =>
        form?.labelOf(code, fallback) ?? fallback;
    String? present(String? v) => (v == null || v.isEmpty) ? null : v;

    final rows = <(String, String)>[];
    if (training != null) {
      void add(String code, String fallback, String? value) {
        final v = present(value);
        if (v != null && shown(code)) rows.add((name(code, fallback), v));
      }

      add(fieldGoal, AppStrings.trainingGoalLabel, training.goal);
      add(
        fieldActivities,
        AppStrings.trainingActivitiesLabel,
        training.activities.isEmpty
            ? null
            : training.activities.map((a) => a.label).join(', '),
      );
      final tension = training.tension;
      if (tension != null) {
        final levelName = form?.levelName(tension);
        add(
          fieldTension,
          AppStrings.trainingTensionLabel,
          levelName == null ? '$tension' : '$tension $levelName',
        );
      }
      add(
        fieldReactions,
        AppStrings.trainingReactionsLabel,
        training.reactions.isEmpty
            ? null
            : training.reactions.map((r) => '${r.label} ${r.level}').join(', '),
      );
      if (training.stopped) {
        add(
          fieldStopped,
          AppStrings.trainingStoppedLabel,
          AppStrings.trainingStoppedText,
        );
      }
      add(fieldNote, AppStrings.trainingNoteLabel, training.note);
      add(fieldNextPlan, AppStrings.trainingNextPlanLabel, training.nextPlan);
      add(fieldHomework, AppStrings.trainingHomeworkLabel, training.homework);
    }
    // 매장 칸의 값 — 교육 부분의 것 다음에 미용 부분의 것.
    for (final section in [FieldSection.training, FieldSection.grooming]) {
      for (final v in record.fieldValues.where((v) => v.section == section)) {
        final value = switch (v.kind) {
          FieldKind.text => present(v.text),
          FieldKind.number =>
            v.number == null
                ? null
                : '${fieldNumberText(v.number!)}${v.unit ?? ''}',
          FieldKind.check => v.checked == true ? '' : null,
        };
        if (value != null) rows.add((v.label, value));
      }
    }
    if (training == null && rows.isEmpty) return const SizedBox.shrink();

    final programTitle = training?.programTitle;
    final sessionNo = training?.sessionNo;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: SizedBox(
        width: double.infinity,
        child: AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (training != null)
                const Text(AppStrings.trainingTitle, style: AppTypography.caption),
              if (programTitle != null) ...[
                const SizedBox(height: AppSpacing.xs),
                AppNameNote(
                  programTitle,
                  sessionNo == null ? null : AppStrings.trainingSession(sessionNo),
                ),
              ],
              for (final (label, value) in rows) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(label, style: AppTypography.caption),
                if (value.isNotEmpty) Text(value, style: AppTypography.body),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
