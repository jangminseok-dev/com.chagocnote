import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/async_body.dart';
import '../../../core/error/error_messages.dart';
import '../../../core/time/time_labels.dart';
import '../../../core/time/today_provider.dart';
import '../../../design/app_theme.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_back_button.dart';
import '../../../design/widgets/app_button.dart';
import '../../../design/widgets/app_card.dart';
import '../../../design/widgets/app_choice_chip.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/app_sheet_action.dart';
import '../../../l10n/app_strings.dart';
import '../../auth/state/shop_selection.dart';
import '../api/program_models.dart';
import '../api/training_models.dart';
import '../state/program_rules.dart';
import '../state/record_rules.dart';
import '../state/training_rules.dart';
import '../state/visit_commands.dart';
import '../state/visit_providers.dart';
import 'level_picker.dart';

/// 처음 긴장 정도의 가장 많은 줄(서버와 같다).
const _maxBaseline = 20;

/// 폼의 목록이 화면 밖에도 미리 그려 두는 길이 — 폼 전체보다 길다.
const _wholeForm = 100000.0;

/// 교육 프로그램 고치기(⑰-3b) — 이름·목표·시작할 때의 상태·시작한 날·처음 긴장 정도.
///
/// 프로그램을 읽은 뒤 한 번만 칸을 채운다. [저장]은 처음 값과 다른 칸만 읽은 프로그램 위에 얹어 보낸다
/// (다른 기기가 고친 칸을 되돌리지 않게). 양식을 읽지 못하면 처음 긴장 정도는 수로만 보이고 싣지 않는다.
/// 고친 것이 있으면 나가기 전에 묻는다.
class ProgramEditScreen extends ConsumerStatefulWidget {
  const ProgramEditScreen({super.key, required this.programId});

  final int programId;

  @override
  ConsumerState<ProgramEditScreen> createState() => _ProgramEditScreenState();
}

class _ProgramEditScreenState extends ConsumerState<ProgramEditScreen> {
  final _name = TextEditingController();
  final _goal = TextEditingController();
  final _background = TextEditingController();
  final _startedOn = TextEditingController();

  /// 시작한 날 칸의 자리 — 틀리면 그 칸으로 굴린다.
  final _startedOnKey = GlobalKey();

  /// 칸을 채운 프로그램. 저장은 이 위에 바꾼 칸만 얹는다.
  TrainingProgram? _base;

  /// 처음 긴장 정도의 줄 — 3a 의 상황 고르기(`reactions`)를 그대로 쓴다.
  TrainingEdit _baseline = const TrainingEdit();
  bool _badStartedOn = false;
  bool _busy = false;
  bool _left = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _goal.dispose();
    _background.dispose();
    _startedOn.dispose();
    super.dispose();
  }

  void _fill(TrainingProgram p) {
    _base = p;
    _name.text = p.name ?? '';
    _goal.text = p.goal ?? '';
    _background.text = p.background ?? '';
    _startedOn.text = startedOnText(p.startedOn);
    _baseline = TrainingEdit(
      reactions: [
        for (final r in p.baseline) (optionId: r.optionId, level: r.level),
      ],
    );
  }

  static List<({int optionId, int level})> _savedRows(TrainingProgram p) => [
    for (final r in p.baseline) (optionId: r.optionId, level: r.level),
  ];

  static bool _sameRows(
    List<({int optionId, int level})> a,
    List<({int optionId, int level})> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// 처음과 다른 글이면 적은 글(빈 글은 지우기), 같으면 null.
  static String? _changed(TextEditingController c, String? saved) =>
      noteOrNull(c.text) == noteOrNull(saved ?? '') ? null : c.text.trim();

  /// 처음 값과 다른 칸만 담는다. 시작한 날을 읽지 못하면 [startedOn] 은 처음 날이다.
  ProgramPatch _patch(TrainingProgram base, DateTime startedOn) {
    final rows = levelRows(_baseline.reactions);
    return ProgramPatch(
      name: _changed(_name, base.name),
      goal: _changed(_goal, base.goal),
      background: _changed(_background, base.background),
      startedOn: sameDay(startedOn, base.startedOn) ? null : startedOn,
      baseline: _sameRows(rows, _savedRows(base)) ? null : rows,
    );
  }

  bool get _dirty {
    final base = _base;
    if (base == null) return false;
    if (_startedOn.text != startedOnText(base.startedOn)) return true;
    return !_patch(base, base.startedOn).isEmpty;
  }

  void _edited() => setState(() {
    _badStartedOn = false;
    _error = null;
  });

  Future<void> _save() async {
    final shopId = ref.read(selectedShopIdProvider);
    final base = _base;
    if (shopId == null || base == null || _busy) return;
    final startedOn = parseStartedOn(_startedOn.text, ref.read(todayProvider));
    if (startedOn == null) {
      setState(() => _badStartedOn = true);
      _revealStartedOn();
      return;
    }
    final patch = _patch(base, startedOn);
    if (patch.isEmpty) {
      _leave();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(visitCommandsProvider).updateProgram(shopId, base, patch);
      if (mounted) _leave();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = messageFor(e);
      });
    }
  }

  /// 문구가 그려진 다음 프레임에 시작한 날 칸이 보이게 굴린다 — 처음 긴장 정도 줄이 많으면 [저장]을
  /// 누를 때 그 칸은 화면 위쪽으로 벗어나 있다.
  void _revealStartedOn() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _startedOnKey.currentContext;
      if (!mounted || target == null) return;
      Scrollable.ensureVisible(
        target,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  void _leave() {
    setState(() => _left = true);
    Navigator.of(context).pop();
  }

  /// 고친 것이 있으면 나가기 전에 한 번 묻는다(서류의 글 고치기와 같다).
  Future<void> _askLeave() async {
    final leave = await AppSheet.show<bool>(
      context,
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Text(
              AppStrings.formLeaveAsk,
              style: AppTypography.bodyStrong,
            ),
          ),
          AppSheetAction(
            label: AppStrings.formLeave,
            onTap: () => Navigator.of(sheet).pop(true),
          ),
          AppSheetAction(
            label: AppStrings.formLeaveStay,
            onTap: () => Navigator.of(sheet).pop(false),
          ),
        ],
      ),
    );
    if (leave == true && mounted) _leave();
  }

  @override
  Widget build(BuildContext context) {
    final shopId = ref.watch(selectedShopIdProvider);
    final key = (shopId: shopId ?? 0, programId: widget.programId);
    final program = shopId == null
        ? const AsyncValue<TrainingProgram>.loading()
        : ref.watch(trainingProgramProvider(key));
    final formAsync = shopId == null
        ? const AsyncValue<TrainingForm>.loading()
        : ref.watch(trainingFormProvider(shopId));
    // 저장하는 동안은 묻지도 나가지도 않는다 — 저장이 끝나면 스스로 닫는다.
    return PopScope(
      canPop: _left || (!_busy && !_dirty),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy && !_left) _askLeave();
      },
      child: Scaffold(
        body: AppBackground(
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    0,
                  ),
                  child: Row(
                    children: [
                      AppBackButton(
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      const Text(
                        AppStrings.programsTitle,
                        style: AppTypography.titleKo,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: AsyncBody<TrainingProgram>(
                    value: program,
                    onRetry: () => ref.invalidate(trainingProgramProvider(key)),
                    builder: (p) {
                      // 처음 온 것으로 한 번만 채운다 — 다시 읽기가 적던 칸을 덮지 않게.
                      if (_base == null) _fill(p);
                      return _form(_base!, formAsync);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _form(TrainingProgram base, AsyncValue<TrainingForm> formAsync) =>
      ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        // 폼 전체를 늘 그려 둔다 — 게으르게 그리면 화면에서 먼 시작한 날 칸은 아직 없어 굴릴 곳을 모른다.
        scrollCacheExtent: const ScrollCacheExtent.pixels(_wholeForm),
        children: [
          _Field(
            label: AppStrings.programNameHint,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  key: const ValueKey('program-name'),
                  controller: _name,
                  enabled: !_busy,
                  maxLines: 1,
                  inputFormatters: [LengthLimitingTextInputFormatter(50)],
                  onChanged: (_) => _edited(),
                ),
                const SizedBox(height: AppSpacing.xs),
                const Text(
                  AppStrings.programNameNote,
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
          _Field(
            label: AppStrings.programGoalLabel,
            child: TextField(
              key: const ValueKey('program-goal'),
              controller: _goal,
              enabled: !_busy,
              maxLines: null,
              inputFormatters: [LengthLimitingTextInputFormatter(500)],
              onChanged: (_) => _edited(),
            ),
          ),
          _Field(
            label: AppStrings.programBackgroundLabel,
            child: TextField(
              key: const ValueKey('program-background'),
              controller: _background,
              enabled: !_busy,
              maxLines: null,
              inputFormatters: [LengthLimitingTextInputFormatter(2000)],
              onChanged: (_) => _edited(),
            ),
          ),
          _Field(
            key: _startedOnKey,
            label: AppStrings.programStartedOnLabel,
            child: TextField(
              key: const ValueKey('program-started-on'),
              controller: _startedOn,
              enabled: !_busy,
              keyboardType: TextInputType.datetime,
              inputFormatters: [LengthLimitingTextInputFormatter(10)],
              decoration: InputDecoration(
                errorText: _badStartedOn
                    ? AppStrings.programStartedOnInvalid
                    : null,
              ),
              onChanged: (_) => _edited(),
            ),
          ),
          _Field(
            label: AppStrings.programBaselineLabel,
            child: _baselineInput(base, formAsync),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(_error!, style: AppTypography.caption),
            ),
          AppButton(
            label: AppStrings.save,
            filled: true,
            busy: _busy,
            onPressed: _busy ? null : _save,
          ),
        ],
      );

  /// 양식이 있으면 상황 칩과 고른 상황마다 여섯 칸. 없으면(읽는 중·실패) 저장된 줄을 수로만 보인다.
  Widget _baselineInput(
    TrainingProgram base,
    AsyncValue<TrainingForm> formAsync,
  ) {
    final form = formAsync.value;
    if (form == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final r in base.baseline)
            Text('${r.label} ${r.level}', style: AppTypography.body),
          if (formAsync.hasError) ...[
            if (base.baseline.isNotEmpty)
              const SizedBox(height: AppSpacing.xs),
            const Text(
              AppStrings.programBaselineUnavailable,
              style: AppTypography.caption,
            ),
          ],
        ],
      );
    }
    final saved = {for (final r in base.baseline) r.optionId: r.label};
    final labels = {...saved, for (final o in form.situations) o.id: o.label};
    final picked = [for (final r in _baseline.reactions) r.optionId];
    final full = picked.length >= _maxBaseline;
    final enabled = !_busy;
    void change(TrainingEdit next) {
      setState(() => _baseline = next);
      _edited();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final o in shownOptions(
              form.situations,
              recent: const [],
              selected: picked.toSet(),
              savedLabels: saved,
            ))
              AppChoiceChip(
                label: o.label,
                selected: picked.contains(o.id),
                onTap: !enabled || (full && !picked.contains(o.id))
                    ? null
                    : () => change(_baseline.toggleSituation(o.id)),
              ),
          ],
        ),
        for (final r in _baseline.reactions)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(labels[r.optionId] ?? '', style: AppTypography.body),
                const SizedBox(height: AppSpacing.xs),
                LevelPicker(
                  levels: form.levels,
                  value: r.level,
                  keyPrefix: 'level-${r.optionId}',
                  label: labels[r.optionId] ?? '',
                  onChanged: enabled
                      ? (v) => change(_baseline.withLevel(r.optionId, v))
                      : null,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// 칸 하나 — 흰 카드에 이름표와 입력.
class _Field extends StatelessWidget {
  const _Field({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: SizedBox(
      width: double.infinity,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: AppTypography.caption),
            const SizedBox(height: AppSpacing.xs),
            child,
          ],
        ),
      ),
    ),
  );
}
