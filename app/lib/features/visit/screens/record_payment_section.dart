import 'package:flutter/material.dart';

import '../../../design/tokens/app_spacing.dart';
import '../../../design/widgets/app_choice_chip.dart';
import '../../../l10n/app_strings.dart';
import '../api/record_models.dart';
import 'record_section.dart';
import 'visit_labels.dart';

/// 결제 수단 — 고른 것을 다시 누르면 비운다.
class RecordPaymentSection extends StatelessWidget {
  const RecordPaymentSection({
    super.key,
    required this.payment,
    required this.onChanged,
  });

  final PaymentMethod? payment;

  /// null 이면 눌리지 않는다(저장 중).
  final ValueChanged<PaymentMethod?>? onChanged;

  @override
  Widget build(BuildContext context) => RecordSection(
    label: AppStrings.paymentLabel,
    child: Wrap(
      spacing: AppSpacing.sm,
      children: [
        for (final method in PaymentMethod.values)
          AppChoiceChip(
            label: paymentLabel(method),
            selected: payment == method,
            onTap: onChanged == null
                ? null
                : () => onChanged!(payment == method ? null : method),
          ),
      ],
    ),
  );
}
