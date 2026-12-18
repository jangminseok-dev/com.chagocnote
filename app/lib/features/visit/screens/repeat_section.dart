import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/error_messages.dart';
import '../../../core/time/today_provider.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_bullet_line.dart';
import '../../../design/widgets/app_button.dart';
import '../../../design/widgets/app_card.dart';
import '../../../design/widgets/app_end_line.dart';
import '../../../design/widgets/app_error_retry.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/app_sheet_action.dart';
import '../../../design/widgets/app_stepper.dart';
import '../../../design/widgets/pressable.dart';
import '../../../l10n/app_strings.dart';
import '../api/visit_models.dart';
import '../state/repeat_rules.dart';
import '../state/visit_commands.dart';
import 'visit_labels.dart';

/// 예약 등록의 `반복` 줄(⑭ 설계 3.7) — 왼쪽 `반복`, 오른쪽 `안 함` / `4주마다, 6번`. 누르면 반복 시트.
class RepeatLine extends StatelessWidget {
  const RepeatLine({super.key, required this.plan, required this.onTap});

  static const lineKey = Key('repeat-line');

  final RepeatPlan? plan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final value = repeatLineValue(plan);
    return Pressable(
      key: lineKey,
      semanticLabel: '${AppStrings.repeatLabel}, $value',
      onTap: onTap,
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
        child: ExcludeSemantics(
          child: Row(
            children: [
              Expanded(
                child: AppEndLine(
                  start: const Text(AppStrings.repeatLabel, style: AppTypography.body),
                  end: Text(value, style: AppTypography.bodyStrong),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              const Icon(Icons.chevron_right, size: 20, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// 반복 시트의 결과 — [plan] 이 null 이면 반복을 껐다. 시트를 닫으면 결과가 없다(그대로 둔다).
typedef RepeatSheetResult = ({RepeatPlan? plan});

/// 반복 시트 — 간격(1~12주)과 횟수(2~12번). [current] 가 없으면 서버의 기본값으로 연다.
/// [petNames] 는 간격의 근거 줄에 쓸 이름(아이 ID → 이름)이다.
Future<RepeatSheetResult?> showRepeatSheet(
  BuildContext context, {
  required int shopId,
  required int customerId,
  required List<int> petIds,
  required Map<int, String> petNames,
  required RepeatPlan? current,
}) => AppSheet.show<RepeatSheetResult>(
  context,
  builder: (_) => _RepeatSheet(
    shopId: shopId,
    customerId: customerId,
    petIds: petIds,
    petNames: petNames,
    current: current,
  ),
);

class _RepeatSheet extends ConsumerStatefulWidget {
  const _RepeatSheet({
    required this.shopId,
    required this.customerId,
    required this.petIds,
    required this.petNames,
    required this.current,
  });

  final int shopId;
  final int customerId;
  final List<int> petIds;
  final Map<int, String> petNames;
  final RepeatPlan? current;

  @override
  ConsumerState<_RepeatSheet> createState() => _RepeatSheetState();
}

class _RepeatSheetState extends ConsumerState<_RepeatSheet> {
  static const _fallbackInterval = 4;

  late int _interval = widget.current?.intervalWeeks ?? _fallbackInterval;
  late int _count = widget.current?.count ?? defaultRepeatCount;
  RepeatDefaults? _defaults;

  /// 기본값을 읽는 중 — 처음 여는 시트(지금 값이 없다)만 기다린다.
  late bool _loading = widget.current == null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final defaults = await ref
          .read(visitCommandsProvider)
          .repeatDefaults(widget.shopId, customerId: widget.customerId, petIds: widget.petIds);
      if (!mounted) return;
      setState(() {
        _defaults = defaults;
        if (widget.current == null) {
          _interval = defaults.intervalWeeks.clamp(minRepeatInterval, maxRepeatInterval);
          _count = defaults.count.clamp(minRepeatCount, maxRepeatCount);
        }
        _loading = false;
      });
    } catch (_) {
      // 기본값은 돕는 것이다 — 못 읽으면 4주·6번에 근거 줄 없이 연다.
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final defaults = _defaults;
    // 근거 줄은 간격이 기본값 그대로일 때만 — 바꾼 뒤에는 사실이 아니다.
    final basis = defaults == null || defaults.intervalWeeks != _interval
        ? null
        : repeatBasisLine(defaults, widget.petNames[defaults.petId]);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(AppStrings.repeatSheetTitle, style: AppTypography.titleKo),
        const SizedBox(height: AppSpacing.lg),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          _StepperRow(
            label: AppStrings.repeatInterval,
            stepper: AppStepper(
              value: _interval,
              min: minRepeatInterval,
              max: maxRepeatInterval,
              label: AppStrings.repeatEvery,
              onChanged: (v) => setState(() => _interval = v),
              decreaseLabel: AppStrings.repeatShorter,
              increaseLabel: AppStrings.repeatLonger,
            ),
            note: basis,
          ),
          const SizedBox(height: AppSpacing.md),
          _StepperRow(
            label: AppStrings.repeatCount,
            stepper: AppStepper(
              value: _count,
              min: minRepeatCount,
              max: maxRepeatCount,
              label: AppStrings.repeatTimes,
              onChanged: (v) => setState(() => _count = v),
              decreaseLabel: AppStrings.repeatFewer,
              increaseLabel: AppStrings.repeatMore,
            ),
            note: AppStrings.repeatCountNote,
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: AppStrings.repeatApply,
            filled: true,
            onPressed: () {
              final current = widget.current;
              // 간격·횟수가 그대로면 뺀 회차를 둔다 — 회차가 같은 날이다.
              final keep = current != null && current.intervalWeeks == _interval && current.count == _count;
              Navigator.of(context).pop((
                plan: RepeatPlan(intervalWeeks: _interval, count: _count, skip: keep ? current.skip : const {}),
              ));
            },
          ),
        ],
        if (widget.current != null)
          AppSheetAction(
            label: AppStrings.repeatTurnOff,
            onTap: () => Navigator.of(context).pop((plan: null)),
          ),
      ],
    );
  }
}

/// 이름표 왼쪽, 스테퍼 오른쪽, 그 아래 작은 회색 글(근거·설명).
class _StepperRow extends StatelessWidget {
  const _StepperRow({required this.label, required this.stepper, this.note});

  final String label;
  final Widget stepper;
  final String? note;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AppEndLine(
        centered: true,
        start: Text(label, style: AppTypography.body),
        end: stepper,
      ),
      if (note case final note?)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Text(note, style: AppTypography.caption),
        ),
    ],
  );
}

/// 저장 단추 위의 회차 목록(⑭ 설계 3.7) — 날짜와 시각, 그 아래 경고. 줄 끝의 [빼기]로 그 회차를 빼고
/// [되돌리기]로 되살린다. 이미 예약이 있는 회차는 처음부터 빠져 있다. 1년 밖 회차가 있으면 한 줄로 알린다.
class RepeatOccurrenceList extends StatelessWidget {
  const RepeatOccurrenceList({
    super.key,
    required this.preview,
    required this.skip,
    required this.onToggle,
    required this.onRetry,
  });

  final AsyncValue<RepeatPreview> preview;
  final Set<int> skip;
  final ValueChanged<int> onToggle;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    // 다시 읽기가 실패하면 앞서 읽은 값이 남아 있다 — 낡은 회차를 보이지 않는다.
    if (preview.hasError) {
      return AppErrorRetry.row(message: loadMessageFor(preview.error!), onRetry: onRetry);
    }
    final data = preview.value;
    if (data == null || preview.isLoading) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.md),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final skipped = effectiveSkip(data, skip);
    final blocked = blockedIndexes(data);
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final o in data.occurrences)
            _OccurrenceRow(
              occurrence: o,
              skipped: skipped.contains(o.index),
              blocked: blocked.contains(o.index),
              canToggle: skipped.contains(o.index)
                  ? !blocked.contains(o.index)
                  : canSkip(data, skip, o.index),
              onToggle: () => onToggle(o.index),
            ),
          if (data.beyondHorizon > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Text(AppStrings.repeatBeyond(data.occurrences.length), style: AppTypography.caption),
            ),
        ],
      ),
    );
  }
}

class _OccurrenceRow extends ConsumerWidget {
  const _OccurrenceRow({
    required this.occurrence,
    required this.skipped,
    required this.blocked,
    required this.canToggle,
    required this.onToggle,
  });

  final RepeatOccurrence occurrence;
  final bool skipped;
  final bool blocked;
  final bool canToggle;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final when = slotLabel(occurrence.startsAt.wall, ref.watch(todayProvider));
    final notes = [
      if (blocked) AppStrings.repeatTaken,
      if (!skipped) for (final w in occurrence.warnings) warningLabel(w),
    ];
    final label = [
      skipped && !blocked ? AppStrings.repeatSkippedLabel(when) : when,
      ...notes,
    ].join(', ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Semantics(
              container: true,
              label: label,
              child: ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        when,
                        style: skipped
                            ? AppTypography.body.copyWith(
                                color: AppColors.secondary,
                                decoration: TextDecoration.lineThrough,
                              )
                            : AppTypography.body,
                      ),
                      for (final note in notes)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: AppBulletLine(note, style: AppTypography.caption),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (canToggle)
            Pressable(
              semanticLabel: skipped ? AppStrings.repeatRestore : AppStrings.repeatSkip,
              onTap: onToggle,
              // 글자뿐인 누를 것 — 누름 영역을 44 로 둔다.
              child: Container(
                constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(left: AppSpacing.md),
                child: ExcludeSemantics(
                  child: Text(
                    skipped ? AppStrings.repeatRestore : AppStrings.repeatSkip,
                    style: AppTypography.caption.copyWith(decoration: TextDecoration.underline),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
