import 'package:flutter/material.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_spacing.dart';
import 'pressable.dart';

/// 검정 원 + 흰 더하기 아이콘의 플로팅 액션 버튼.
class AppFab extends StatelessWidget {
  const AppFab({
    super.key,
    required this.onPressed,
    this.icon = Icons.add,
    this.semanticLabel,
  });

  final VoidCallback onPressed;
  final IconData icon;
  final String? semanticLabel;

  /// 버튼의 지름.
  static const double size = 50;

  /// 이 버튼이 떠 있는 화면의 목록 끝에 둘 여백 — 끝까지 굴리면 마지막 줄이 버튼(과 그 아래 탭 띠) 위로
  /// 올라와 가려지지 않는다. 고정값으로 두면 아래 안전 영역이 있는 기기에서 그만큼 버튼 밑에 깔린다.
  ///
  /// Scaffold 는 본문이 탭 띠 밑으로 깔릴 때(`extendBody`) 띠의 높이를, 아니면 기기의 아래 안전 영역을
  /// `MediaQuery` 의 아래 여백으로 알려 주고, 버튼은 그 위로 [kFloatingActionButtonMargin] 만큼 떠 있다.
  static double listEndSpace(BuildContext context) =>
      MediaQuery.paddingOf(context).bottom +
      kFloatingActionButtonMargin +
      size +
      AppSpacing.sm;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onPressed,
      semanticLabel: semanticLabel ?? '추가',
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          color: AppColors.ink,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Icon(icon, color: AppColors.white, size: 22),
      ),
    );
  }
}
