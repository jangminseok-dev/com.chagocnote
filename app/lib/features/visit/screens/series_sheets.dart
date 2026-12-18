import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/time/today_provider.dart';

import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_bullet_line.dart';
import '../../../design/widgets/app_button.dart';
import '../../../design/widgets/app_name_note.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../l10n/app_strings.dart';
import '../api/visit_models.dart';
import '../state/repeat_rules.dart';
import 'send_bundle_sheet.dart';

/// 반복 예약에서 무엇을 하는가 — 바꾸기(수정·옮기기)와 취소는 묻는 글만 다르다.
enum SeriesAction { change, cancel }

/// 범위 시트의 답. [family] 가 false 면 이 예약의 아이만이다.
class SeriesChoice {
  const SeriesChoice(this.scope, {this.family = true});

  final SeriesScope scope;
  final bool family;
}

/// 반복 예약의 범위를 묻는다(⑭ 설계 3.7) — `이 예약만` / `이후 전부`. 이후 전부이고 같은 회차에 다른 아이가
/// 있으면([familyNames] 가 둘 이상 — 첫 이름이 이 예약의 아이) 누구의 것인지 한 번 더 묻는다.
/// 닫으면 null — 아무것도 하지 않는다.
Future<SeriesChoice?> askSeriesScope(
  BuildContext context, {
  required SeriesAction action,
  required List<String> familyNames,
}) async {
  final scope = await AppSheet.show<SeriesScope>(
    context,
    builder: (context) => _ChoiceSheet(
      question: action == SeriesAction.change ? AppStrings.seriesChangeQuestion : AppStrings.seriesCancelQuestion,
      note: action == SeriesAction.change ? AppStrings.seriesChangeNote : AppStrings.seriesCancelNote,
      choices: [
        (AppStrings.seriesThisOnly, SeriesScope.thisOnly),
        (AppStrings.seriesFollowing, SeriesScope.following),
      ],
    ),
  );
  if (scope == null) return null;
  if (scope == SeriesScope.thisOnly || familyNames.length < 2 || !context.mounted) {
    return SeriesChoice(scope);
  }
  final family = await AppSheet.show<bool>(
    context,
    builder: (context) => _ChoiceSheet(
      question: action == SeriesAction.change ? AppStrings.seriesFamilyChange : AppStrings.seriesFamilyCancel,
      choices: [
        (AppStrings.seriesFamilyAll(familyNames.join(', ')), true),
        (AppStrings.seriesFamilyOne(familyNames.first), false),
      ],
    ),
  );
  return family == null ? null : SeriesChoice(scope, family: family);
}

class _ChoiceSheet<T> extends StatelessWidget {
  const _ChoiceSheet({required this.question, this.note, required this.choices});

  final String question;
  final String? note;
  final List<(String, T)> choices;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(question, style: AppTypography.bodyStrong, textAlign: TextAlign.center),
      if (note case final note?)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Text(note, style: AppTypography.caption, textAlign: TextAlign.center),
        ),
      const SizedBox(height: AppSpacing.lg),
      for (final (i, (label, value)) in choices.indexed) ...[
        if (i > 0) const SizedBox(height: AppSpacing.sm),
        AppButton(label: label, filled: i == 0, onPressed: () => Navigator.of(context).pop(value)),
      ],
    ],
  );
}

/// 옮길 수 없는 회차를 보이고 그것만 빼고 옮길지 묻는다. 옮겨 갈 날짜와 까닭, 가족이면 아이 이름.
/// 빼고 옮기면 true, 취소하거나 닫으면 false.
Future<bool> confirmSkipConflicts(
  BuildContext context,
  List<SeriesConflict> conflicts, {
  Map<int, String> petNames = const {},
}) async {
  final named = petNames.length > 1;
  final sure = await AppSheet.show<bool>(
    context,
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(AppStrings.seriesConflictTitle, style: AppTypography.bodyStrong, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.md),
        for (final c in conflicts)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppNameNote(
                  slotLabel(c.startsAt.wall, ProviderScope.containerOf(context).read(todayProvider)),
                  named ? petNames[c.petId] : null,
                  nameStyle: AppTypography.body,
                ),
                AppBulletLine(conflictReasonLabel(c.reason), style: AppTypography.caption),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: skipConflictsLabel(conflicts.length),
          filled: true,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(label: AppStrings.cancel, onPressed: () => Navigator.of(context).pop(false)),
      ],
    ),
  );
  return sure == true;
}

/// 서버가 써 준 보낼 글(바뀐 예약 안내·취소 안내)이 있으면 보낼 것 시트를 띄운다. 없으면 아무것도 하지 않는다.
Future<void> showSeriesNotice(BuildContext context, List<BundlePart> notice) async {
  if (notice.isEmpty || !context.mounted) return;
  await AppSheet.show<bool>(context, builder: (_) => SendBundleSheet(parts: notice));
}
