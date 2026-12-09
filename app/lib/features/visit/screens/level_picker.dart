import 'package:flutter/material.dart';

import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_radius.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/pressable.dart';
import '../../../l10n/app_strings.dart';
import '../api/training_models.dart';

/// 긴장 정도를 고르는 여섯 칸 — 한 줄에 같은 폭이다.
///
/// 색·그림 없이 고른 칸만 잉크로 채운다. 누르면 [onChanged] 를 부른다(같은 수를 다시 눌러도 부른다 —
/// 비우는 것은 `TrainingEdit` 가 한다). 길게 누르면 단계의 뜻을 시트로 보인다.
class LevelPicker extends StatelessWidget {
  const LevelPicker({
    super.key,
    required this.levels,
    required this.value,
    required this.onChanged,
    required this.label,
    this.keyPrefix,
  });

  final List<TrainingLevel> levels;
  final int? value;
  final ValueChanged<int>? onChanged;

  /// 칸의 이름표에 붙는 칸 이름 — `'{label} {수} {이름}'`.
  final String label;

  /// 칸의 위젯 키 앞부분 — `'$keyPrefix-{수}'`. 이름표는 겹칠 수 있어 정체(ID)로 만든다. 없으면 키를 달지 않는다.
  final String? keyPrefix;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return Row(
      children: [
        for (var i = 0; i < levels.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: _LevelCell(
              key: keyPrefix == null
                  ? null
                  : ValueKey('$keyPrefix-${levels[i].value}'),
              level: levels[i],
              selected: value == levels[i].value,
              semanticLabel: '$label ${levels[i].value} ${levels[i].name}',
              onTap: onChanged == null
                  ? null
                  : () => onChanged(levels[i].value),
              onLongPress: () => showLevelGuide(context, levels),
            ),
          ),
        ],
      ],
    );
  }
}

class _LevelCell extends StatelessWidget {
  const _LevelCell({
    super.key,
    required this.level,
    required this.selected,
    required this.semanticLabel,
    required this.onTap,
    required this.onLongPress,
  });

  final TrainingLevel level;
  final bool selected;
  final String semanticLabel;
  final VoidCallback? onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    onLongPress: onLongPress,
    semanticLabel: semanticLabel,
    selected: selected,
    child: Container(
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? AppColors.ink : AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(
          color: selected ? AppColors.ink : AppColors.line,
          width: 1,
        ),
      ),
      child: ExcludeSemantics(
        child: Text(
          '${level.value}',
          style: AppTypography.body.copyWith(
            color: selected ? AppColors.white : AppColors.ink,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    ),
  );
}

/// 여섯 단계의 이름과 뜻을 시트로 보인다 — 글은 서버가 준 것이다.
Future<void> showLevelGuide(BuildContext context, List<TrainingLevel> levels) =>
    AppSheet.show<void>(
      context,
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(AppStrings.levelGuideTitle, style: AppTypography.bodyStrong),
          const SizedBox(height: AppSpacing.sm),
          for (final l in levels)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${l.value} ${l.name}', style: AppTypography.body),
                  Text(l.text, style: AppTypography.caption),
                ],
              ),
            ),
        ],
      ),
    );
