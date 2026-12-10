import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/app_sheet_action.dart';
import '../../../design/widgets/pressable.dart';
import '../../../l10n/app_strings.dart';
import '../../auth/state/shop_selection.dart';
import '../api/program_models.dart';
import '../state/program_rules.dart';
import '../state/visit_providers.dart';
import 'program_sheets.dart';

/// 반려동물 상세 [기록] 탭 맨 위의 교육 프로그램 줄(⑰-3b) — 진행 중인 프로그램마다 한 줄, 끝난 것은 한 줄로
/// 묶고, 맨 끝에 만들기. 읽는 중이거나 읽지 못하면 아무것도 그리지 않는다(탭의 본문이 아니다).
/// 직접 쉬게 둔 아이에게는 만들기 줄이 없다(서버가 막는다).
class PetProgramsSection extends ConsumerWidget {
  const PetProgramsSection({
    super.key,
    required this.petId,
    required this.passedAway,
  });

  final int petId;
  final bool passedAway;

  Future<void> _create(BuildContext context, int shopId) async {
    final program = await showProgramCreateSheet(
      context,
      shopId: shopId,
      petId: petId,
    );
    if (program != null && context.mounted) {
      context.push('/training-programs/${program.id}');
    }
  }

  Future<void> _pickEnded(
    BuildContext context,
    List<ProgramSummary> ended,
  ) async {
    final id = await AppSheet.show<int>(
      context,
      // 끝난 프로그램이 많으면 줄 목록을 굴린다.
      builder: (sheet) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheet).height * 0.6,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final p in ended)
                AppSheetAction(
                  label: programLine(p),
                  onTap: () => Navigator.of(sheet).pop(p.id),
                ),
            ],
          ),
        ),
      ),
    );
    if (id != null && context.mounted) context.push('/training-programs/$id');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shopId = ref.watch(selectedShopIdProvider);
    if (shopId == null) return const SizedBox.shrink();
    final async = ref.watch(
      petProgramsProvider((shopId: shopId, petId: petId)),
    );
    // 읽는 중·실패면 줄이 없다 — 실패를 먼저 본다(다시 읽는 중에 옛 값을 들고 있어도 그리지 않는다).
    if (async.hasError) return const SizedBox.shrink();
    final list = async.value;
    if (list == null) return const SizedBox.shrink();
    final ended = list.endedPrograms;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final p in list.activePrograms)
          _Line(
            key: ValueKey('program-row-${p.id}'),
            text: programLine(p),
            onTap: () => context.push('/training-programs/${p.id}'),
          ),
        if (ended.isNotEmpty)
          _Line(
            key: const ValueKey('program-row-ended'),
            text: AppStrings.programEndedCount(ended.length),
            muted: true,
            onTap: () => _pickEnded(context, ended),
          ),
        if (!passedAway)
          _Line(
            key: const ValueKey('program-row-create'),
            text: AppStrings.programCreate,
            muted: true,
            onTap: () => _create(context, shopId),
          ),
      ],
    );
  }
}

/// 찾기 줄과 같은 모양 — 작은 그림 + 글, 높이 44.
class _Line extends StatelessWidget {
  const _Line({
    super.key,
    required this.text,
    required this.onTap,
    this.muted = false,
  });

  final String text;
  final VoidCallback onTap;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      semanticLabel: text,
      onTap: onTap,
      child: ExcludeSemantics(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              const Icon(Icons.school_outlined, size: 18, color: AppColors.secondary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  text,
                  style: muted ? AppTypography.caption : AppTypography.body,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
