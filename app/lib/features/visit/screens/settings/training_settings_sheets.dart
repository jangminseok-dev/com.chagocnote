import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../design/tokens/app_spacing.dart';
import '../../../../design/tokens/app_typography.dart';
import '../../../../design/widgets/app_button.dart';
import '../../../../design/widgets/app_sheet.dart';
import '../../../../l10n/app_strings.dart';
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
}) => AppSheet.show<String>(
  context,
  builder: (_) => _NameSheet(
    title: title,
    initial: initial,
    defaultLabel: defaultLabel,
    resetLabel: resetLabel,
  ),
);

class _NameSheet extends StatefulWidget {
  const _NameSheet({
    required this.title,
    required this.initial,
    this.defaultLabel,
    this.resetLabel,
  });

  final String title;
  final String initial;
  final String? defaultLabel;
  final String? resetLabel;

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
