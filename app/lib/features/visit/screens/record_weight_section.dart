import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../l10n/app_strings.dart';
import 'record_section.dart';

/// 몸무게 칸.
class RecordWeightSection extends StatelessWidget {
  const RecordWeightSection({
    super.key,
    required this.controller,
    required this.errorText,
  });

  final TextEditingController controller;
  final String? errorText;

  @override
  Widget build(BuildContext context) => RecordSection(
    label: AppStrings.weightLabel,
    child: TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
        LengthLimitingTextInputFormatter(5),
      ],
      decoration: InputDecoration(
        hintText: AppStrings.weightHint,
        suffixText: AppStrings.weightUnit,
        errorText: errorText,
      ),
    ),
  );
}
