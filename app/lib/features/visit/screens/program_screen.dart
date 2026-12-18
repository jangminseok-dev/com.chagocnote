import 'package:chagocnote/design/widgets/app_end_line.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/error/async_body.dart';
import '../../../core/error/error_messages.dart';
import '../../../design/app_theme.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_back_button.dart';
import '../../../design/widgets/app_button.dart';
import '../../../design/widgets/app_card.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/app_sheet_action.dart';
import '../../../design/widgets/app_snack_bar.dart';
import '../../../design/widgets/pressable.dart';
import '../../../l10n/app_strings.dart';
import '../../auth/state/shop_selection.dart';
import '../api/program_models.dart';
import '../api/training_models.dart';
import '../state/program_rules.dart';
import '../state/visit_commands.dart';
import '../state/visit_providers.dart';
import 'program_sheets.dart';

/// `···` 시트의 항목.
enum _More { edit, delete }

/// 교육 프로그램 한 개(⑰-3b) — 제목과 진행 상태, 목표·시작할 때의 상태, 처음 → 지금, 회차, [끝내기]/[다시 열기].
/// `···` 에 [고치기]와 사장만 [지우기]. 쓰기는 프로그램을 다시 읽게 하므로 다녀와도 따로 읽지 않는다.
class ProgramScreen extends ConsumerStatefulWidget {
  const ProgramScreen({super.key, required this.programId});

  final int programId;

  @override
  ConsumerState<ProgramScreen> createState() => _ProgramScreenState();
}

class _ProgramScreenState extends ConsumerState<ProgramScreen> {
  bool _busy = false;

  /// 지운 프로그램 — 지운 뒤 화면이 닫히는 동안 이것을 그린다. 지우기가 프로그램을 다시 읽게 해
  /// 404 가 오므로, 지운 뒤에는 프로바이더를 보지 않는다(닫히는 화면에 오류 띠가 뜨지 않게).
  TrainingProgram? _deleted;

  void _openEdit() =>
      context.push('/training-programs/${widget.programId}/edit');

  Future<void> _openMore() async {
    final owner = ref.read(isOwnerProvider);
    final choice = await AppSheet.show<_More>(
      context,
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppSheetAction(
            label: AppStrings.programEdit,
            onTap: () => Navigator.of(sheet).pop(_More.edit),
          ),
          if (owner)
            AppSheetAction(
              label: AppStrings.programDelete,
              onTap: () => Navigator.of(sheet).pop(_More.delete),
            ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    switch (choice) {
      case _More.edit:
        _openEdit();
      case _More.delete:
        await _delete();
    }
  }

  /// 한 번 묻고 지운다. 지우면 `true` 로 이 화면을 닫는다 — 기록 화면이 지운 프로그램의 이음을 푼다.
  Future<void> _delete() async {
    final shopId = ref.read(selectedShopIdProvider);
    if (shopId == null || _busy) return;
    final confirmed = await AppSheet.show<bool>(
      context,
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            AppStrings.programDeleteAsk,
            style: AppTypography.bodyStrong,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          const Text(
            AppStrings.programDeleteNote,
            style: AppTypography.caption,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: AppStrings.programDelete,
            filled: true,
            onPressed: () => Navigator.of(sheet).pop(true),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: AppStrings.cancel,
            onPressed: () => Navigator.of(sheet).pop(false),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final shown = ref
        .read(
          trainingProgramProvider((
            shopId: shopId,
            programId: widget.programId,
          )),
        )
        .value;
    setState(() => _busy = true);
    try {
      await ref
          .read(visitCommandsProvider)
          .deleteProgram(shopId, widget.programId);
      if (!mounted) return;
      setState(() => _deleted = shown);
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      AppSnackBar.show(context, messageFor(e));
    }
  }

  /// [끝내기] — 까닭을 받아 끝낸다. 그만두면 보내지 않는다.
  Future<void> _end(TrainingProgram program) async {
    if (_busy) return;
    final note = await showProgramEndSheet(context);
    if (note == null || !mounted) return;
    await _update(program, ProgramPatch(ended: true, endNote: note));
  }

  Future<void> _update(TrainingProgram base, ProgramPatch patch) async {
    final shopId = ref.read(selectedShopIdProvider);
    if (shopId == null || _busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(visitCommandsProvider).updateProgram(shopId, base, patch);
    } catch (e) {
      if (mounted) AppSnackBar.show(context, messageFor(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shopId = ref.watch(selectedShopIdProvider);
    final key = (shopId: shopId ?? 0, programId: widget.programId);
    final deleted = _deleted;
    final program = deleted != null
        ? AsyncValue<TrainingProgram>.data(deleted)
        : shopId == null
        ? const AsyncValue<TrainingProgram>.loading()
        : ref.watch(trainingProgramProvider(key));
    // 양식은 칸 이름만 빌린다 — 읽기 전·실패면 기본 이름이다.
    final formAsync = shopId == null
        ? null
        : ref.watch(trainingFormProvider(shopId));
    final form = formAsync == null || formAsync.hasError
        ? null
        : formAsync.value;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 머리는 로딩·오류 상태에서도 보인다 — 오류에 갇혀도 뒤로 갈 수 있다.
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.sm,
                  0,
                ),
                child: Row(
                  children: [
                    const AppBackButton(),
                    const Spacer(),
                    if (program.hasValue)
                      Pressable(
                        semanticLabel: AppStrings.more,
                        onTap: _busy ? null : _openMore,
                        child: const Icon(Icons.more_horiz),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: AsyncBody<TrainingProgram>(
                  value: program,
                  onRetry: () => ref.invalidate(trainingProgramProvider(key)),
                  onRefresh: () =>
                      ref.refresh(trainingProgramProvider(key).future),
                  builder: (p) => _body(p, form),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(TrainingProgram p, TrainingForm? form) {
    final ended = p.endedOn;
    final goal = p.goal;
    final background = p.background;
    final endNote = p.endNote;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        Text(p.title, style: AppTypography.titleKo),
        const SizedBox(height: AppSpacing.xs),
        Text(
          ended == null
              ? '${AppStrings.programActive}, ${AppStrings.programStartedOnLine(p.startedOn)}'
              : AppStrings.programEndedLine(ended),
          style: AppTypography.caption,
        ),
        if (ended != null && endNote != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(endNote, style: AppTypography.body),
          ),
        const SizedBox(height: AppSpacing.lg),
        if (goal == null && background == null)
          _Card(
            child: _TextRow(
              label: AppStrings.programFillPrompt,
              onTap: _busy ? null : _openEdit,
            ),
          )
        else
          _Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (goal != null) ...[
                  const Text(
                    AppStrings.programGoalLabel,
                    style: AppTypography.caption,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(goal, style: AppTypography.body),
                ],
                if (goal != null && background != null)
                  const SizedBox(height: AppSpacing.lg),
                if (background != null) ...[
                  const Text(
                    AppStrings.programBackgroundLabel,
                    style: AppTypography.caption,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _FoldedText(
                    text: background,
                    label: AppStrings.programBackgroundLabel,
                  ),
                ],
              ],
            ),
          ),
        if (p.progress.isNotEmpty)
          _Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  AppStrings.programProgressTitle,
                  style: AppTypography.caption,
                ),
                for (final row in p.progress)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            row.label,
                            style: AppTypography.body,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Text(progressText(row), style: AppTypography.body),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                AppStrings.programSessionsTitle,
                style: AppTypography.caption,
              ),
              if (p.sessions.isEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                const Text(
                  AppStrings.programSessionsEmpty,
                  style: AppTypography.body,
                ),
                const SizedBox(height: AppSpacing.xs),
                const Text(
                  AppStrings.programSessionsEmptyNote,
                  style: AppTypography.caption,
                ),
              ],
              for (final s in p.sessions)
                _SessionRow(
                  session: s,
                  meta: sessionMeta(
                    s,
                    tensionLabel:
                        form?.labelOf(
                          fieldTension,
                          AppStrings.trainingTensionLabel,
                        ) ??
                        AppStrings.trainingTensionLabel,
                    stoppedLabel:
                        form?.labelOf(
                          fieldStopped,
                          AppStrings.trainingStoppedLabel,
                        ) ??
                        AppStrings.trainingStoppedLabel,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (ended == null)
          AppButton(
            label: AppStrings.programEnd,
            busy: _busy,
            onPressed: _busy ? null : () => _end(p),
          )
        else
          AppButton(
            label: AppStrings.programReopen,
            busy: _busy,
            onPressed: _busy
                ? null
                : () => _update(p, const ProgramPatch(ended: false)),
          ),
      ],
    );
  }
}

/// 묶음 하나 — 폭을 채운 흰 카드.
class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: SizedBox(width: double.infinity, child: AppCard(child: child)),
  );
}

/// 글자뿐인 누를 줄 — 높이 44, 끝에 화살표.
class _TextRow extends StatelessWidget {
  const _TextRow({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: label,
    child: SizedBox(
      width: double.infinity,
      height: 44,
      child: ExcludeSemantics(
        child: Row(
          children: [
            Expanded(child: Text(label, style: AppTypography.body)),
            const Icon(
              Icons.chevron_right,
              size: 18,
              color: AppColors.muted,
            ),
          ],
        ),
      ),
    ),
  );
}

/// 세 줄을 넘는 글은 세 줄로 접고 [더 보기]/[접기]를 둔다.
class _FoldedText extends StatefulWidget {
  const _FoldedText({required this.text, required this.label});

  final String text;

  /// 스크린리더가 [더 보기]를 무엇의 것인지 함께 읽도록 붙이는 칸 이름.
  final String label;

  @override
  State<_FoldedText> createState() => _FoldedTextState();
}

class _FoldedTextState extends State<_FoldedText> {
  static const _lines = 3;
  bool _open = false;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final painter = TextPainter(
        text: TextSpan(text: widget.text, style: AppTypography.body),
        maxLines: _lines,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: constraints.maxWidth);
      final long = painter.didExceedMaxLines;
      painter.dispose();
      if (!long) return Text(widget.text, style: AppTypography.body);
      final action = _open ? AppStrings.programLess : AppStrings.programMore;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.text,
            style: AppTypography.body,
            maxLines: _open ? null : _lines,
            overflow: _open ? null : TextOverflow.ellipsis,
          ),
          Pressable(
            onTap: () => setState(() => _open = !_open),
            semanticLabel: '${widget.label} $action',
            child: SizedBox(
              height: 44,
              child: Align(
                alignment: Alignment.centerLeft,
                widthFactor: 1,
                child: ExcludeSemantics(
                  child: Text(
                    action,
                    style: AppTypography.body.copyWith(
                      color: AppColors.secondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// 회차 한 줄 — 회차와 오른쪽 끝의 날짜, 한 것, 긴장 정도와 멈춤, 메모 앞부분(흐린 글 두 줄까지). 누르면 방문 상세.
class _SessionRow extends StatelessWidget {
  const _SessionRow({required this.session, required this.meta});

  final ProgramSession session;
  final List<String> meta;

  @override
  Widget build(BuildContext context) {
    final head = AppStrings.programSessionLine(session.sessionNo, session.date);
    final raw = session.noteHead;
    final note = raw == null || raw.isEmpty ? null : raw;
    return Pressable(
      onTap: () => context.push('/visits/${session.visitId}'),
      // 줄 안의 글은 한 번씩만 읽게 이름표에 모으고 글자는 뺀다.
      semanticLabel: [head, ...meta, ?note].join(', '),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: ExcludeSemantics(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppEndLine(
                      start: Text(AppStrings.trainingSession(session.sessionNo), style: AppTypography.bodyStrong),
                      end: Text(
                        AppStrings.monthDay(session.date),
                        style: AppTypography.caption.onLineOf(AppTypography.bodyStrong),
                      ),
                    ),
                    for (final line in meta) Text(line, style: AppTypography.body),
                    if (note != null)
                      Text(
                        note,
                        style: AppTypography.caption,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right,
                size: 18,
                color: AppColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
