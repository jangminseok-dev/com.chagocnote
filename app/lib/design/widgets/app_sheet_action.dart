import 'package:chagocnote/design/widgets/app_name_note.dart';
import 'package:flutter/material.dart';

import '../tokens/app_spacing.dart';
import '../tokens/app_typography.dart';
import 'pressable.dart';

/// 시트(`AppSheet`) 안의 한 줄 항목 — 누르면 [onTap]. 보통 `Navigator.pop(값)`을 넘긴다.
class AppSheetAction extends StatelessWidget {
  const AppSheetAction({super.key, required this.label, this.note, required this.onTap});

  final String label;

  /// 이름 옆에 회색으로 띄워 놓는 덧붙는 값("4회차").
  final String? note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      semanticLabel: note == null ? label : '$label, $note',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        alignment: Alignment.center,
        child: ExcludeSemantics(child: AppNameNote(label, note, nameStyle: AppTypography.body)),
      ),
    );
  }
}
