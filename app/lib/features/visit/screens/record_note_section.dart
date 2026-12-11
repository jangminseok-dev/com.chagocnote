import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/record_rules.dart';
import 'record_section.dart';

/// 메모 칸 하나(케어 메모·내부 메모) — 제목 줄 오른쪽에 마이크.
class RecordNoteSection extends StatelessWidget {
  const RecordNoteSection({
    super.key,
    required this.label,
    required this.hint,
    required this.fieldKey,
    required this.controller,
    required this.focusNode,
    required this.mic,
  });

  final String label;
  final String hint;

  /// 글 칸의 키 — 테스트와 흐름이 이것으로 칸을 찾는다.
  final Key fieldKey;
  final TextEditingController controller;
  final FocusNode focusNode;
  final Widget mic;

  @override
  Widget build(BuildContext context) => RecordSection(
    label: label,
    trailing: mic,
    child: TextField(
      key: fieldKey,
      controller: controller,
      focusNode: focusNode,
      maxLines: null,
      inputFormatters: [LengthLimitingTextInputFormatter(maxNoteLength)],
      decoration: InputDecoration(hintText: hint),
    ),
  );
}
