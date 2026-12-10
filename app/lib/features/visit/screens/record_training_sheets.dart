import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/error/error_messages.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_button.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../l10n/app_strings.dart';
import '../api/training_models.dart';

/// 교육 부분 [빼기]의 확인 시트. 빼면 true, 그만두면 false.
Future<bool> confirmRemoveTraining(BuildContext context) async {
  final ok = await AppSheet.show<bool>(
    context,
    builder: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          AppStrings.trainingRemoveAsk,
          style: AppTypography.bodyStrong,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.xs),
        const Text(
          AppStrings.trainingRemoveNote,
          style: AppTypography.caption,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: AppStrings.trainingRemoveConfirm,
          filled: true,
          onPressed: () => Navigator.of(sheet).pop(true),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: AppStrings.cancel,
          onPressed: () => Navigator.of(sheet).pop(false),
        ),
      ],
    ),
  );
  return ok == true;
}

/// 항목 더하기 시트 — 이름 한 칸(30자)과 [더하기]. 보내는 중·오류 글은 시트가 든다.
class TrainingOptionSheet extends StatefulWidget {
  const TrainingOptionSheet({super.key, required this.submit});

  final Future<TrainingOption> Function(String label) submit;

  @override
  State<TrainingOptionSheet> createState() => _TrainingOptionSheetState();
}

class _TrainingOptionSheetState extends State<TrainingOptionSheet> {
  final _name = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final label = _name.text.trim();
    if (label.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final option = await widget.submit(label);
      if (mounted) Navigator.of(context).pop(option);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = messageFor(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(AppStrings.trainingOptionAdd, style: AppTypography.titleKo),
      const SizedBox(height: AppSpacing.md),
      TextField(
        key: const ValueKey('option-name'),
        controller: _name,
        autofocus: true,
        enabled: !_busy,
        inputFormatters: [LengthLimitingTextInputFormatter(30)],
        decoration: const InputDecoration(
          hintText: AppStrings.trainingOptionHint,
        ),
      ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Text(_error!, style: AppTypography.caption),
        ),
      const SizedBox(height: AppSpacing.md),
      AppButton(
        label: AppStrings.trainingOptionSubmit,
        filled: true,
        busy: _busy,
        onPressed: _busy ? null : _submit,
      ),
    ],
  );
}
