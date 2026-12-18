import 'package:chagocnote/design/widgets/app_name_note.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_radius.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_card.dart';
import '../../../design/widgets/app_choice_chip.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/app_sheet_action.dart';
import '../../../design/widgets/app_switch.dart';
import '../../../design/widgets/pressable.dart';
import '../../../l10n/app_strings.dart';
import '../api/record_models.dart';
import '../api/training_models.dart';
import '../state/training_rules.dart';
import 'level_picker.dart';
import 'record_field_inputs.dart';

/// 묶음 사이의 세로 간격. 마이크 줄은 이름표가 높이 44 줄의 가운데라 그만큼 덜 띄운다.
const _plainLead = AppSpacing.xl;
const _micLead = AppSpacing.md;

/// 한 것을 고를 수 있는 가장 많은 수, 상황별 긴장 정도의 가장 많은 줄(서버와 같다).
const _maxPicks = 20;

/// 글 칸 하나 — 컨트롤러·포커스·마이크는 기록 화면이 만든다.
class TrainingTextSlot {
  const TrainingTextSlot({
    required this.controller,
    required this.focusNode,
    required this.mic,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final Widget mic;
}

/// 교육 부분이 닫혀 있을 때의 한 줄. [busy] 면 누름을 받지 않고 작은 스피너가 돈다.
class TrainingClosedRow extends StatelessWidget {
  const TrainingClosedRow({
    super.key,
    required this.programLine,
    required this.busy,
    required this.onTap,
  });

  final String? programLine;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final line = programLine;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Pressable(
        onTap: busy ? null : onTap,
        semanticLabel: line == null
            ? AppStrings.trainingAdd
            : AppStrings.trainingAddFor(line),
        child: SizedBox(
          width: double.infinity,
          child: AppCard(
            child: Row(
              children: [
                const ExcludeSemantics(
                  child: Icon(Icons.add, size: 20, color: AppColors.ink),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: ExcludeSemantics(
                    // 단추에는 하는 일만 — 이어질 프로그램은 그 아래에 작게 적는다.
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(AppStrings.trainingAdd, style: AppTypography.body),
                        if (line != null) Text(line, style: AppTypography.caption),
                      ],
                    ),
                  ),
                ),
                if (busy)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 기록 화면의 교육 부분. 상태를 들지 않는다 — 값과 콜백을 받는다.
/// [onChanged] 가 null 이면(저장 중) 아무것도 눌리지 않는다.
class RecordTrainingSection extends StatelessWidget {
  const RecordTrainingSection({
    super.key,
    required this.form,
    required this.draft,
    required this.saved,
    required this.edit,
    required this.onChanged,
    required this.onRemove,
    required this.onAddOption,
    required this.goal,
    required this.note,
    required this.nextPlan,
    required this.homework,
    this.fields,
    this.extraLabels = const {},
    this.onCreateProgram,
    this.onLoadDraft,
    this.onOpenProgram,
    this.createdPrograms = const {},
  });

  final TrainingForm form;
  final TrainingDraft? draft;
  final RecordTraining? saved;
  final TrainingEdit edit;
  final ValueChanged<TrainingEdit>? onChanged;
  final VoidCallback? onRemove;
  final Future<void> Function(TrainingList)? onAddOption;
  final TrainingTextSlot goal;
  final TrainingTextSlot note;
  final TrainingTextSlot nextPlan;
  final TrainingTextSlot homework;

  /// 교육 부분의 매장 칸.
  final Widget? fields;

  /// 이 화면에서 더한 항목의 이름 — 양식을 다시 읽기 전에도 보인다.
  final Map<int, String> extraLabels;

  /// 프로그램 만들기 — 기록 화면이 만들기 시트를 띄운다.
  final VoidCallback? onCreateProgram;

  /// 초안을 모를 때(읽는 중·실패) 프로그램 줄을 누르면 기록 화면이 초안을 기다리거나 다시 읽어 준다.
  /// 읽지 못했거나 이미 기다리는 중이면 null 이다.
  final Future<TrainingDraft?> Function()? onLoadDraft;

  /// 프로그램 보기 — 이어진 프로그램의 화면으로 간다.
  final ValueChanged<int>? onOpenProgram;

  /// 이 화면에서 만든 프로그램의 제목 — 초안을 다시 읽기 전에도 보인다.
  final Map<int, String> createdPrograms;

  bool get _enabled => onChanged != null;

  void _change(TrainingEdit next) => onChanged?.call(next);

  String _label(String code, String fallback) => form.labelOf(code, fallback);

  @override
  Widget build(BuildContext context) {
    final shown = edit.shownTension;
    final levelText = shown == null
        ? AppStrings.levelLegend
        : form.levels
              .firstWhere(
                (l) => l.value == shown,
                orElse: () => TrainingLevel(
                  value: shown,
                  name: '',
                  text: AppStrings.levelLegend,
                ),
              )
              .text;
    final programs = draft?.programs ?? const <DraftProgram>[];
    // 묶음 사이는 같은 간격이다. 마이크 줄(높이 44)은 이름표가 줄 가운데라 그만큼 덜 띄우고,
    // 프로그램 줄(늘 있다) 바로 아래는 그 줄의 아래 여백만큼 덜 띄운다.
    var after = AppSpacing.sm;
    double lead({required bool mic}) {
      final v = (mic ? _micLead : _plainLead) - after;
      after = 0;
      return v < 0 ? 0 : v;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: SizedBox(
        width: double.infinity,
        child: AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      AppStrings.trainingTitle,
                      style: AppTypography.bodyStrong,
                    ),
                  ),
                  Pressable(
                    onTap: _enabled ? onRemove : null,
                    semanticLabel: AppStrings.trainingRemove,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.sm,
                      ),
                      child: ExcludeSemantics(
                        child: Text(
                          AppStrings.trainingRemove,
                          style: AppTypography.body.copyWith(
                            color: AppColors.secondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              _block(
                _label(fieldProgram, AppStrings.trainingProgramLabel),
                _programLine(context, programs),
                code: fieldProgram,
                lead: _plainLead,
              ),
              if (!form.isHidden(fieldGoal))
                _text(
                  fieldGoal,
                  AppStrings.trainingGoalLabel,
                  goal,
                  'training-goal',
                  maxLength: 300,
                  multiline: false,
                  lead: lead(mic: true),
                ),
              if (!form.isHidden(fieldActivities))
                _block(
                  _label(fieldActivities, AppStrings.trainingActivitiesLabel),
                  _chips(
                    TrainingList.activity,
                    form.activities,
                    recent: draft?.activityIds ?? const [],
                    picked: edit.activityIds,
                    savedLabels: {
                      ...extraLabels,
                      for (final a in saved?.activities ?? const []) a.id: a.label,
                    },
                    onToggle: (id) => _change(edit.toggleActivity(id)),
                  ),
                  code: fieldActivities,
                  lead: lead(mic: false),
                ),
              if (!form.isHidden(fieldReactions))
                _block(
                  _label(fieldReactions, AppStrings.trainingReactionsLabel),
                  _reactions(),
                  code: fieldReactions,
                  lead: lead(mic: false),
                ),
              if (!form.isHidden(fieldTension))
                _block(
                  _label(fieldTension, AppStrings.trainingTensionLabel),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LevelPicker(
                        levels: form.levels,
                        value: shown,
                        keyPrefix: 'level-tension',
                        label: _label(
                          fieldTension,
                          AppStrings.trainingTensionLabel,
                        ),
                        onChanged: _enabled
                            ? (v) => _change(edit.withTension(v))
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(levelText, style: AppTypography.caption),
                    ],
                  ),
                  code: fieldTension,
                  lead: lead(mic: false),
                ),
              if (!form.isHidden(fieldStopped))
                _block(
                  _label(fieldStopped, AppStrings.trainingStoppedLabel),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          AppStrings.trainingStoppedText,
                          style: AppTypography.body,
                        ),
                      ),
                      AppSwitch(
                        value: edit.stopped,
                        semanticLabel: AppStrings.trainingStoppedText,
                        onChanged: _enabled
                            ? (v) => _change(edit.withStopped(v))
                            : null,
                      ),
                    ],
                  ),
                  code: fieldStopped,
                  lead: lead(mic: false),
                ),
              if (!form.isHidden(fieldNote))
                _text(
                  fieldNote,
                  AppStrings.trainingNoteLabel,
                  note,
                  'training-note',
                  maxLength: 1000,
                  multiline: true,
                  lead: lead(mic: true),
                ),
              if (!form.isHidden(fieldNextPlan))
                _text(
                  fieldNextPlan,
                  AppStrings.trainingNextPlanLabel,
                  nextPlan,
                  'training-nextPlan',
                  maxLength: 300,
                  multiline: false,
                  lead: lead(mic: true),
                ),
              if (!form.isHidden(fieldHomework))
                _text(
                  fieldHomework,
                  AppStrings.trainingHomeworkLabel,
                  homework,
                  'training-homework',
                  maxLength: 500,
                  multiline: true,
                  lead: lead(mic: true),
                ),
              ?fields,
            ],
          ),
        ),
      ),
    );
  }

  /// 이름표 끝에 적는 누가 보는지. 내부 글 칸 둘은 매장만, 그 밖은 알림장에 싣는 칸만 적는다.
  String? _mark(String code) {
    if (code == fieldNote || code == fieldNextPlan) {
      return AppStrings.trainingShopOnly;
    }
    return form.fields[code]?.reportVisible == true
        ? AppStrings.trainingGoesToReport
        : null;
  }

  Widget _block(
    String label,
    Widget child, {
    Widget? trailing,
    required String code,
    required double lead,
  }) => Padding(
    padding: EdgeInsets.only(top: lead),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (trailing == null)
          FieldName(label, mark: _mark(code))
        else
          Row(
            children: [
              Expanded(child: FieldName(label, mark: _mark(code))),
              trailing,
            ],
          ),
        const SizedBox(height: AppSpacing.xs),
        child,
      ],
    ),
  );

  Widget _text(
    String code,
    String fallback,
    TrainingTextSlot slot,
    String key, {
    required int maxLength,
    required bool multiline,
    required double lead,
  }) => _block(
    _label(code, fallback),
    TextField(
      key: ValueKey(key),
      controller: slot.controller,
      focusNode: slot.focusNode,
      enabled: _enabled,
      maxLines: multiline ? null : 1,
      inputFormatters: [LengthLimitingTextInputFormatter(maxLength)],
    ),
    trailing: slot.mic,
    code: code,
    lead: lead,
  );

  /// 프로그램 줄의 글자. 이어져 있지 않으면 `잇지 않음`. 제목은 초안 → 이 화면에서 만든 것 →
  /// 저장된 것 차례로 찾는다(초안이 먼저라 다른 화면에서 고친 이름이 보인다).
  (String, String?) _programText(List<DraftProgram> programs) {
    final id = edit.programId;
    if (id == null) return (AppStrings.trainingProgramNone, null);
    final s = saved;
    final fromSaved = s != null && s.programId == id;
    DraftProgram? program;
    for (final p in programs) {
      if (p.id == id) program = p;
    }
    final title =
        program?.title ??
        createdPrograms[id] ??
        (fromSaved ? s.programTitle : null) ??
        AppStrings.trainingProgramLabel;
    final no = fromSaved && s.sessionNo != null
        ? s.sessionNo
        : program?.nextSessionNo;
    return (title, no == null ? null : AppStrings.trainingSession(no));
  }

  /// 고르기 시트의 프로그램 줄 — 초안의 진행 중 프로그램, 이 화면에서 만들었는데 초안에 아직 없는 것,
  /// 저장된 기록이 이어진 끝낸 프로그램 차례다. 끝낸 프로그램은 지금 고른 것과 상관없이 남는다
  /// (`잇지 않음` 을 골랐다가 되돌릴 수 있게).
  List<({int id, String label, String? note})> _choices(List<DraftProgram> programs) {
    final listed = {for (final p in programs) p.id};
    final s = saved;
    final endedId = s?.programId;
    final endedTitle = s?.programTitle;
    return [
      for (final p in programs)
        (
          id: p.id,
          label: p.title,
          note: AppStrings.trainingSession(p.nextSessionNo),
        ),
      for (final c in createdPrograms.entries)
        if (!listed.contains(c.key)) (id: c.key, label: c.value, note: null),
      if (endedId != null &&
          endedTitle != null &&
          !listed.contains(endedId) &&
          !createdPrograms.containsKey(endedId))
        (id: endedId, label: endedTitle, note: null),
    ];
  }

  /// 고를 것도 이어진 것도 없으면 줄이 `프로그램 만들기` 이고 누르면 곧바로 만든다. 다만 초안을 모르면
  /// (읽는 중·실패) 고를 것이 없는지도 모른다 — 줄은 `잇지 않음` 이고, 누르면 초안을 받아 본 뒤 정한다
  /// (모르는 채 만들면 진행 중인 프로그램을 또 만든다). 이어진 것·만든 것이 있어도 초안을 모르면 같다 —
  /// 초안의 다른 진행 중 프로그램이 빠진 시트를 띄우지 않는다.
  Widget _programLine(BuildContext context, List<DraftProgram> programs) {
    final choices = _choices(programs);
    final none = choices.isEmpty && edit.programId == null;
    final create = none && draft != null;
    // 제목과 그 옆의 회차 — 회차는 덧붙는 값이라 회색으로 띄워 놓는다.
    final (text, note) = create
        ? (AppStrings.programCreateShort, null)
        : _programText(programs);
    return Pressable(
      onTap: !_enabled
          ? null
          : create
          ? onCreateProgram
          : draft == null
          ? () => _loadThenChoose(context)
          : () => _pickProgram(context, choices),
      semanticLabel: note == null ? text : '$text, $note',
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: ExcludeSemantics(
            child: Row(
              children: [
                Expanded(child: AppNameNote(text, note, nameStyle: AppTypography.body)),
                if (_enabled)
                  const Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: AppColors.muted,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 초안을 모르는 채 줄을 눌렀다 — 기록 화면이 받아 준 초안으로 정한다. 고를 것이 생기면 고르기 시트,
  /// 정말 없으면 만들기다. 받지 못했으면(실패는 기록 화면이 알린다) 아무것도 열지 않는다.
  Future<void> _loadThenChoose(BuildContext context) async {
    final load = onLoadDraft;
    if (load == null) return;
    final loaded = await load();
    if (loaded == null || !context.mounted) return;
    // 기다리는 사이 바뀐 것(고른 항목·저장 중)은 이 요소에 지금 걸린 설정으로 본다.
    final now = context.widget as RecordTrainingSection;
    if (!now._enabled) return;
    final choices = now._choices(loaded.programs);
    if (choices.isEmpty && now.edit.programId == null) {
      now.onCreateProgram?.call();
    } else {
      await now._pickProgram(context, choices);
    }
  }

  /// 고르기 시트 — 프로그램 줄들 → `잇지 않음` → `프로그램 보기`(이어져 있을 때) → `프로그램 만들기`.
  Future<void> _pickProgram(
    BuildContext context,
    List<({int id, String label, String? note})> choices,
  ) {
    final id = edit.programId;
    return AppSheet.show<void>(
      context,
      builder: (sheet) {
        void choose(int? programId) {
          Navigator.of(sheet).pop();
          _change(edit.withProgram(programId));
        }

        void closeThen(VoidCallback action) {
          Navigator.of(sheet).pop();
          action();
        }

        final open = onOpenProgram;
        final create = onCreateProgram;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 프로그램이 많으면 그 줄들만 굴린다 — 아래 줄들은 늘 보인다.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheet).height * 0.6,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final c in choices)
                      AppSheetAction(label: c.label, note: c.note, onTap: () => choose(c.id)),
                  ],
                ),
              ),
            ),
            AppSheetAction(
              label: AppStrings.trainingProgramNone,
              onTap: () => choose(null),
            ),
            if (id != null && open != null)
              AppSheetAction(
                label: AppStrings.programView,
                onTap: () => closeThen(() => open(id)),
              ),
            if (create != null)
              AppSheetAction(
                label: AppStrings.programCreateShort,
                onTap: () => closeThen(create),
              ),
          ],
        );
      },
    );
  }

  Widget _chips(
    TrainingList list,
    List<TrainingOption> all, {
    required List<int> recent,
    required List<int> picked,
    required Map<int, String> savedLabels,
    required ValueChanged<int> onToggle,
  }) {
    final options = shownOptions(
      all,
      recent: recent,
      selected: picked.toSet(),
      savedLabels: savedLabels,
    );
    final full = picked.length >= _maxPicks;
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final o in options)
          AppChoiceChip(
            label: o.label,
            selected: picked.contains(o.id),
            onTap: !_enabled || (full && !picked.contains(o.id))
                ? null
                : () => onToggle(o.id),
          ),
        Pressable(
          key: ValueKey(
            list == TrainingList.activity ? 'add-activity' : 'add-situation',
          ),
          onTap: !_enabled || onAddOption == null
              ? null
              : () => onAddOption!(list),
          semanticLabel: AppStrings.trainingOptionAdd,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: AppColors.line, width: 1),
            ),
            child: const Center(
              widthFactor: 1,
              child: ExcludeSemantics(child: Text('+', style: AppTypography.body)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _reactions() {
    final labels = {
      ...extraLabels,
      for (final o in form.situations) o.id: o.label,
      for (final r in saved?.reactions ?? const <TrainingReaction>[])
        r.optionId: r.label,
    };
    final picked = [for (final r in edit.reactions) r.optionId];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _chips(
          TrainingList.situation,
          form.situations,
          recent: draft?.situationIds ?? const [],
          picked: picked,
          savedLabels: {
            ...extraLabels,
            for (final r in saved?.reactions ?? const <TrainingReaction>[])
              r.optionId: r.label,
          },
          onToggle: (id) => _change(edit.toggleSituation(id)),
        ),
        for (final r in edit.reactions)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(labels[r.optionId] ?? '', style: AppTypography.body),
                const SizedBox(height: AppSpacing.xs),
                LevelPicker(
                  levels: form.levels,
                  value: r.level,
                  keyPrefix: 'level-${r.optionId}',
                  label: labels[r.optionId] ?? '',
                  onChanged: _enabled
                      ? (v) => _change(edit.withLevel(r.optionId, v))
                      : null,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
