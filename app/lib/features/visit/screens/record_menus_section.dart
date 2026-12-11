import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_choice_chip.dart';
import '../../../l10n/app_strings.dart';
import '../api/visit_models.dart';
import 'record_section.dart';

/// 실제 메뉴와 금액 — 메뉴 칩과, 고른 메뉴마다의 금액 칸.
class RecordMenusSection extends StatelessWidget {
  const RecordMenusSection({
    super.key,
    required this.chips,
    required this.lines,
    required this.amounts,
    required this.onToggle,
    required this.onAmountChanged,
  });

  /// 보일 칩(지금 메뉴와, 기록에 남은 보관된 메뉴).
  final List<Menu> chips;

  /// 고른 메뉴(고른 순서)와 메뉴마다의 금액 칸.
  final List<({int menuId, String name})> lines;
  final Map<int, TextEditingController> amounts;

  /// 칩을 눌렀다. null 이면 눌리지 않는다(저장 중).
  final ValueChanged<Menu>? onToggle;
  final VoidCallback onAmountChanged;

  @override
  Widget build(BuildContext context) {
    final selected = {for (final l in lines) l.menuId};
    return RecordSection(
      label: AppStrings.recordMenusLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final menu in chips)
                AppChoiceChip(
                  label: menu.name,
                  selected: selected.contains(menu.menuId),
                  onTap: onToggle == null ? null : () => onToggle!(menu),
                ),
            ],
          ),
          for (final l in lines)
            Row(
              children: [
                Expanded(child: Text(l.name, style: AppTypography.body)),
                SizedBox(
                  width: 140,
                  child: TextField(
                    key: ValueKey('amount-${l.menuId}'),
                    controller: amounts[l.menuId],
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.end,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(9),
                    ],
                    decoration: const InputDecoration(
                      hintText: AppStrings.amountHint,
                      suffixText: AppStrings.wonUnit,
                    ),
                    onChanged: (_) => onAmountChanged(),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
