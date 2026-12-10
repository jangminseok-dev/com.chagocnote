import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/error_messages.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_button.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/app_switch.dart';
import '../../../l10n/app_strings.dart';
import '../api/program_models.dart';
import '../state/visit_commands.dart';
import '../state/visit_providers.dart';

/// 교육 프로그램 만들기 시트를 띄운다. 만들면 그 프로그램으로, 그만두면 null 로 닫힌다.
Future<TrainingProgram?> showProgramCreateSheet(
  BuildContext context, {
  required int shopId,
  required int petId,
}) => AppSheet.show<TrainingProgram>(
  context,
  builder: (_) => ProgramCreateSheet(shopId: shopId, petId: petId),
);

/// 만들기 시트 — 이름 한 칸(50자)과, 잇지 않은 교육 기록이 있으면 잇기 스위치(기본 켬).
/// 수를 모르면(목록을 읽는 중·처음부터 실패) 스위치 없이 잇는다(서버의 기본과 같다).
/// 보내는 중·오류 글은 시트가 든다 — 실패하면 시트가 남아 까닭을 보인다.
class ProgramCreateSheet extends ConsumerStatefulWidget {
  const ProgramCreateSheet({
    super.key,
    required this.shopId,
    required this.petId,
  });

  final int shopId;
  final int petId;

  @override
  ConsumerState<ProgramCreateSheet> createState() => _ProgramCreateSheetState();
}

class _ProgramCreateSheetState extends ConsumerState<ProgramCreateSheet> {
  final _name = TextEditingController();
  bool _attach = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit({required bool askAttach}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final program = await ref
          .read(visitCommandsProvider)
          .createProgram(
            widget.shopId,
            widget.petId,
            ProgramCreate(
              name: _name.text,
              attachPast: askAttach ? _attach : true,
            ),
          );
      if (mounted) Navigator.of(context).pop(program);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = messageFor(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // 한 번 읽은 수는 다시 읽기가 실패해도 들고 있다 — 끈 스위치가 사라지지 않게.
    final unlinked = ref
        .watch(
          petProgramsProvider((shopId: widget.shopId, petId: widget.petId)),
        )
        .value
        ?.unlinkedCount;
    final attachCount = unlinked != null && unlinked > 0 ? unlinked : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(AppStrings.programCreate, style: AppTypography.titleKo),
        const SizedBox(height: AppSpacing.md),
        TextField(
          key: const ValueKey('program-create-name'),
          controller: _name,
          autofocus: true,
          enabled: !_busy,
          maxLines: 1,
          inputFormatters: [LengthLimitingTextInputFormatter(50)],
          decoration: const InputDecoration(
            hintText: AppStrings.programNameHint,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        const Text(AppStrings.programNameNote, style: AppTypography.caption),
        if (attachCount != null) ...[
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: Text(
                  AppStrings.programAttachPast(attachCount),
                  style: AppTypography.body,
                ),
              ),
              AppSwitch(
                value: _attach,
                semanticLabel: AppStrings.programAttachPast(attachCount),
                onChanged: _busy ? null : (v) => setState(() => _attach = v),
              ),
            ],
          ),
          const Text(
            AppStrings.programAttachPastNote,
            style: AppTypography.caption,
          ),
        ],
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(_error!, style: AppTypography.caption),
          ),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: AppStrings.programCreateSubmit,
          filled: true,
          busy: _busy,
          onPressed: _busy
              ? null
              : () => _submit(askAttach: attachCount != null),
        ),
      ],
    );
  }
}

/// 끝내기 시트를 띄운다. 끝내면 적은 까닭(빈 글이면 `''`)으로, 그만두면 null 로 닫힌다.
Future<String?> showProgramEndSheet(BuildContext context) =>
    AppSheet.show<String>(context, builder: (_) => const _EndSheet());

/// 끝낸 까닭 한 칸(200자, 한 줄)과 [끝내기].
class _EndSheet extends StatefulWidget {
  const _EndSheet();

  @override
  State<_EndSheet> createState() => _EndSheetState();
}

class _EndSheetState extends State<_EndSheet> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(AppStrings.programEndTitle, style: AppTypography.titleKo),
      const SizedBox(height: AppSpacing.md),
      TextField(
        key: const ValueKey('program-end-note'),
        controller: _note,
        maxLines: 1,
        inputFormatters: [LengthLimitingTextInputFormatter(200)],
        decoration: const InputDecoration(
          hintText: AppStrings.programEndNoteHint,
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      AppButton(
        label: AppStrings.programEnd,
        filled: true,
        onPressed: () => Navigator.of(context).pop(_note.text.trim()),
      ),
    ],
  );
}
