import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../design/tokens/app_colors.dart';
import '../../../../design/tokens/app_spacing.dart';
import '../../../../design/tokens/app_typography.dart';
import '../../../../design/widgets/app_button.dart';
import '../../../../design/widgets/app_choice_chip.dart';
import '../../../../design/widgets/app_sheet.dart';
import '../../../../design/widgets/app_switch.dart';
import '../../../../design/widgets/pressable.dart';
import '../../../../l10n/app_strings.dart';
import '../../api/record_models.dart';
import '../../api/training_models.dart';
import '../../state/training_settings_rules.dart';

/// 이름을 바꾸는 시트. 저장하면 다듬은 이름, [resetLabel] 을 누르면 빈 글 `''`(기본 이름으로), 닫으면 null.
/// 이름에 문제가 있으면 시트 안에 말하고 닫지 않는다. [resetLabel] 이 null 이면 되돌리기가 없다.
Future<String?> showSettingNameSheet(
  BuildContext context, {
  required String title,
  required String initial,
  String? defaultLabel,
  String? resetLabel,
}) async {
  final result = await AppSheet.show<Object>(
    context,
    builder: (_) => _NameSheet(
      title: title,
      initial: initial,
      defaultLabel: defaultLabel,
      resetLabel: resetLabel,
    ),
  );
  return result is String ? result : null;
}

/// 항목 이름 시트에서 `지우기` 를 눌렀다는 표.
class SettingRemoveChosen {
  const SettingRemoveChosen();
}

/// 항목 이름 시트 — [showSettingNameSheet] 에 [removeLabel] 의 `지우기` 줄이 더해진다.
/// 다듬은 이름(String), 지우기([SettingRemoveChosen]), 닫으면 null.
Future<Object?> showOptionNameSheet(
  BuildContext context, {
  required String title,
  required String initial,
  String? removeLabel,
}) => AppSheet.show<Object>(
  context,
  builder: (_) =>
      _NameSheet(title: title, initial: initial, removeLabel: removeLabel),
);

/// 한 번 묻는 시트. [confirmLabel] 을 누르면 true, 취소·닫기는 false.
Future<bool> showSettingConfirmSheet(
  BuildContext context, {
  required String message,
  required String confirmLabel,
}) async {
  final confirmed = await AppSheet.show<bool>(
    context,
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          message,
          style: AppTypography.body,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: confirmLabel,
          filled: true,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: AppStrings.cancel,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
    ),
  );
  return confirmed == true;
}

/// ▲▼ 두 개. 눌리지 않을 때는 [onUp]·[onDown] 이 null 이다(맨 위·맨 아래·쓰는 중·직원).
class SettingMoveButtons extends StatelessWidget {
  const SettingMoveButtons({
    super.key,
    required this.id,
    required this.name,
    required this.onUp,
    required this.onDown,
  });

  final int id;
  final String name;
  final VoidCallback? onUp;
  final VoidCallback? onDown;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Pressable(
          key: ValueKey('move-up-$id'),
          semanticLabel: AppStrings.moveUpOf(name),
          onTap: onUp,
          child: Icon(
            Icons.keyboard_arrow_up,
            size: 20,
            color: onUp == null ? AppColors.line : AppColors.ink,
          ),
        ),
        Pressable(
          key: ValueKey('move-down-$id'),
          semanticLabel: AppStrings.moveDownOf(name),
          onTap: onDown,
          child: Icon(
            Icons.keyboard_arrow_down,
            size: 20,
            color: onDown == null ? AppColors.line : AppColors.ink,
          ),
        ),
      ],
    );
  }
}

/// 매장 칸 시트의 결과 — 지우기이거나, 종류·이름·단위·알림장에 보이기.
class RecordFieldSheetResult {
  const RecordFieldSheetResult({
    this.remove = false,
    this.kind = FieldKind.text,
    this.label = '',
    this.unit,
    this.reportVisible = false,
  });

  final bool remove;
  final FieldKind kind;
  final String label;

  /// 수 칸에만, 빈 글은 null.
  final String? unit;
  final bool reportVisible;
}

/// 매장 칸을 더하거나(`initial` null) 고치는 시트. 고칠 때 종류는 글로만 보이고 `지우기` 가 있다.
/// 닫으면 null.
Future<RecordFieldSheetResult?> showRecordFieldSheet(
  BuildContext context, {
  RecordField? initial,
}) => AppSheet.show<RecordFieldSheetResult>(
  context,
  builder: (_) => _RecordFieldSheet(initial: initial),
);

class _RecordFieldSheet extends StatefulWidget {
  const _RecordFieldSheet({this.initial});

  final RecordField? initial;

  @override
  State<_RecordFieldSheet> createState() => _RecordFieldSheetState();
}

class _RecordFieldSheetState extends State<_RecordFieldSheet> {
  late final _name = TextEditingController(text: widget.initial?.label ?? '');
  late final _unit = TextEditingController(text: widget.initial?.unit ?? '');
  late FieldKind _kind = widget.initial?.kind ?? FieldKind.text;
  late bool _reportVisible = widget.initial?.reportVisible ?? false;
  String? _nameProblem;
  String? _unitProblem;

  bool get _editing => widget.initial != null;

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    super.dispose();
  }

  static String _kindName(FieldKind k) => switch (k) {
    FieldKind.text => AppStrings.recordFieldKindText,
    FieldKind.number => AppStrings.recordFieldKindNumber,
    FieldKind.check => AppStrings.recordFieldKindCheck,
  };

  void _submit() {
    final nameProblem = settingLabelProblem(_name.text);
    final unitProblem =
        _kind == FieldKind.number ? fieldUnitProblem(_unit.text) : null;
    if (nameProblem != null || unitProblem != null) {
      setState(() {
        _nameProblem = nameProblem;
        _unitProblem = unitProblem;
      });
      return;
    }
    Navigator.of(context).pop(
      RecordFieldSheetResult(
        kind: _kind,
        label: cleanSettingLabel(_name.text)!,
        unit: _kind == FieldKind.number ? cleanSettingLabel(_unit.text) : null,
        reportVisible: _reportVisible,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 작은 화면에서 키보드가 올라오면 몸통이 굴러가서 [지우기]까지 닿는다(AppSheet 는 그대로).
    return Flexible(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _editing ? AppStrings.recordFieldEdit : AppStrings.recordFieldAdd,
              style: AppTypography.titleKo,
            ),
            const SizedBox(height: AppSpacing.md),
            if (_editing)
              Text(_kindName(_kind), style: AppTypography.bodyStrong)
            else
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (final k in FieldKind.values)
                    AppChoiceChip(
                      label: _kindName(k),
                      selected: _kind == k,
                      onTap: () => setState(() => _kind = k),
                    ),
                ],
              ),
            const SizedBox(height: AppSpacing.xs),
            const Text(
              AppStrings.recordFieldKindFixed,
              style: AppTypography.caption,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _name,
              inputFormatters: [LengthLimitingTextInputFormatter(settingNameMax)],
              decoration: InputDecoration(
                hintText: AppStrings.trainingOptionHint,
                errorText: _nameProblem,
              ),
            ),
            if (_kind == FieldKind.number) ...[
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _unit,
                decoration: InputDecoration(
                  labelText: AppStrings.recordFieldUnit,
                  hintText: AppStrings.recordFieldUnitHint,
                  errorText: _unitProblem,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    AppStrings.recordFieldReportVisible,
                    style: AppTypography.body,
                  ),
                ),
                AppSwitch(
                  value: _reportVisible,
                  semanticLabel: AppStrings.recordFieldReportVisible,
                  onChanged: (on) => setState(() => _reportVisible = on),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(label: AppStrings.save, filled: true, onPressed: _submit),
            if (_editing) ...[
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: AppStrings.programDelete,
                onPressed: () => Navigator.of(
                  context,
                ).pop(const RecordFieldSheetResult(remove: true)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NameSheet extends StatefulWidget {
  const _NameSheet({
    required this.title,
    required this.initial,
    this.defaultLabel,
    this.resetLabel,
    this.removeLabel,
  });

  final String title;
  final String initial;
  final String? defaultLabel;
  final String? resetLabel;
  final String? removeLabel;

  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  late final _controller = TextEditingController(text: widget.initial);
  String? _problem;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final problem = settingLabelProblem(_controller.text);
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    Navigator.of(context).pop(cleanSettingLabel(_controller.text));
  }

  @override
  Widget build(BuildContext context) {
    final defaultLabel = widget.defaultLabel;
    final resetLabel = widget.resetLabel;
    final removeLabel = widget.removeLabel;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.title, style: AppTypography.titleKo),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _controller,
          autofocus: true,
          inputFormatters: [LengthLimitingTextInputFormatter(settingNameMax)],
          decoration: InputDecoration(
            hintText: AppStrings.trainingOptionHint,
            errorText: _problem,
          ),
        ),
        if (defaultLabel != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            AppStrings.trainingFieldDefaultName(defaultLabel),
            style: AppTypography.caption,
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        AppButton(label: AppStrings.save, filled: true, onPressed: _submit),
        if (resetLabel != null) ...[
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: resetLabel,
            onPressed: () => Navigator.of(context).pop(''),
          ),
        ],
        if (removeLabel != null) ...[
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: removeLabel,
            onPressed: () =>
                Navigator.of(context).pop(const SettingRemoveChosen()),
          ),
        ],
      ],
    );
  }
}

/// 긴장 정도 여섯 단계의 수·이름·뜻과, 바꿀 수 없다는 한 줄을 보이는 시트.
Future<void> showTrainingLevelsSheet(
  BuildContext context,
  List<TrainingLevel> levels,
) => AppSheet.show<void>(
  context,
  builder: (_) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(AppStrings.trainingLevelsRow, style: AppTypography.titleKo),
      const SizedBox(height: AppSpacing.md),
      for (final level in levels)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 24,
                child: Text('${level.value}', style: AppTypography.bodyStrong),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(level.name, style: AppTypography.bodyStrong),
                    Text(level.text, style: AppTypography.caption),
                  ],
                ),
              ),
            ],
          ),
        ),
      const SizedBox(height: AppSpacing.xs),
      const Text(AppStrings.trainingLevelsFixed, style: AppTypography.caption),
    ],
  ),
);
