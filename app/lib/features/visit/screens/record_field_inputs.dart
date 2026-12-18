import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_switch.dart';
import '../../../l10n/app_strings.dart';
import '../api/record_models.dart';
import '../api/training_models.dart';

/// 칸의 이름표 — 끝에 흐린 글로 누가 보는지([mark])를 적는다. 이름표가 길면 이름표가 말줄임되고
/// 표시는 남는다.
class FieldName extends StatelessWidget {
  const FieldName(this.label, {super.key, this.mark, this.style});

  final String label;
  final String? mark;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Flexible(
        child: Text(
          label,
          style: style ?? AppTypography.caption,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      if (mark case final mark?) ...[
        const SizedBox(width: AppSpacing.sm),
        Text(mark, style: AppTypography.caption),
      ],
    ],
  );
}

/// 매장이 더한 칸의 입력들. 글 칸은 한 줄 200자, 수 칸은 숫자 자판에 단위가 붙고,
/// 체크 칸은 스위치다. 값은 컨트롤러·[checked] 가 들고 이 위젯은 상태가 없다.
class RecordFieldInputs extends StatelessWidget {
  const RecordFieldInputs({
    super.key,
    required this.fields,
    required this.controllers,
    required this.checked,
    required this.onChecked,
    required this.badNumbers,
    required this.enabled,
    this.fieldKeys = const {},
  });

  final List<RecordField> fields;
  final Map<int, TextEditingController> controllers;
  final Set<int> checked;
  final void Function(int fieldId, bool on) onChecked;
  final Set<int> badNumbers;
  final bool enabled;

  /// 칸마다의 자리(이름표·입력·문구를 함께 감싼다) — 틀린 칸으로 굴릴 때 쓴다.
  final Map<int, GlobalKey> fieldKeys;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final f in fields)
        KeyedSubtree(key: fieldKeys[f.id], child: _input(f)),
    ],
  );

  String? _mark(RecordField f) =>
      f.reportVisible ? AppStrings.trainingGoesToReport : null;

  Widget _input(RecordField f) {
    final key = ValueKey('field-${f.id}');
    switch (f.kind) {
      case FieldKind.check:
        return Row(
          children: [
            Expanded(child: FieldName(f.label, mark: _mark(f), style: AppTypography.body)),
            AppSwitch(
              key: key,
              value: checked.contains(f.id),
              semanticLabel: f.label,
              onChanged: enabled ? (on) => onChecked(f.id, on) : null,
            ),
          ],
        );
      case FieldKind.text:
        return _labeled(
          f,
          TextField(
            key: key,
            controller: controllers[f.id],
            enabled: enabled,
            maxLines: 1,
            inputFormatters: [LengthLimitingTextInputFormatter(200)],
          ),
        );
      case FieldKind.number:
        return _labeled(
          f,
          TextField(
            key: key,
            controller: controllers[f.id],
            enabled: enabled,
            maxLines: 1,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              LengthLimitingTextInputFormatter(7),
            ],
            decoration: InputDecoration(
              suffixText: f.unit,
              errorText: badNumbers.contains(f.id)
                  ? AppStrings.fieldNumberInvalid
                  : null,
              errorMaxLines: 2,
            ),
          ),
        );
    }
  }

  Widget _labeled(RecordField f, Widget input) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldName(f.label, mark: _mark(f)),
        const SizedBox(height: AppSpacing.xs),
        input,
      ],
    ),
  );
}
