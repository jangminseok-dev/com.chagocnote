import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../l10n/app_strings.dart';
import 'record_section.dart';

/// 총액 칸.
class RecordTotalSection extends StatelessWidget {
  const RecordTotalSection({
    super.key,
    required this.controller,
    required this.errorText,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String? errorText;

  /// 손으로 고쳤다.
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => RecordSection(
    label: AppStrings.totalLabel,
    child: TextField(
      key: const ValueKey('total'),
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(9),
      ],
      decoration: InputDecoration(
        suffixText: AppStrings.wonUnit,
        errorText: errorText,
      ),
      onChanged: (_) => onChanged(),
    ),
  );
}
