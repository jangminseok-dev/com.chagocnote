import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/async_body.dart';
import '../../../../core/error/error_messages.dart';
import '../../../../core/router/screen_keys.dart';
import '../../../../design/app_theme.dart';
import '../../../../design/tokens/app_spacing.dart';
import '../../../../design/tokens/app_typography.dart';
import '../../../../design/widgets/app_back_button.dart';
import '../../../../design/widgets/app_button.dart';
import '../../../../design/widgets/app_card.dart';
import '../../../../design/widgets/app_switch.dart';
import '../../../../design/widgets/pressable.dart';
import '../../../../l10n/app_strings.dart';
import '../../../auth/state/shop_selection.dart';
import '../../api/training_models.dart';
import '../../state/training_settings_commands.dart';
import '../../state/visit_commands.dart';
import '../../state/visit_providers.dart';
import 'training_settings_sheets.dart';

const _optionLimit = 60;

/// 설정 → 교육 기록 → 고르는 목록(한 것·상황, ⑰-3c). 항목을 켜고 끄고 이름을 바꾸고 더하고 지우고 ▲▼ 로
/// 옮긴다. 쓰기는 한 번에 하나이고, 시트가 닫힌 뒤에는 **보내는 때** 읽은 양식에서 항목을 다시 찾아 보낸다.
/// 바꾸는 것은 사장만이고 직원에게는 읽기 전용이다.
class TrainingOptionsScreen extends ConsumerStatefulWidget {
  const TrainingOptionsScreen({super.key, required this.list});

  final TrainingList list;

  @override
  ConsumerState<TrainingOptionsScreen> createState() =>
      _TrainingOptionsScreenState();
}

class _TrainingOptionsScreenState extends ConsumerState<TrainingOptionsScreen> {
  bool _busy = false;
  String? _errorText;

  int? get _shopId => ref.read(selectedShopIdProvider);

  String get _title => widget.list == TrainingList.activity
      ? AppStrings.trainingListActivity
      : AppStrings.trainingListSituation;

  /// 방금 읽은 양식인가 — 다시 읽는 중이나 다시 읽기 실패(이전 값)면 아니다.
  bool _fresh(int shopId) {
    final form = ref.read(trainingFormProvider(shopId));
    return !form.isLoading && !form.hasError;
  }

  /// 보이는 차례 — `position` 다음 `id`.
  List<TrainingOption> _ordered(TrainingForm form) {
    final items = widget.list == TrainingList.activity
        ? form.activities
        : form.situations;
    return [...items]
      ..sort((a, b) {
        final byPosition = a.position.compareTo(b.position);
        return byPosition != 0 ? byPosition : a.id.compareTo(b.id);
      });
  }

  Future<void> _send(
    Future<void> Function(int shopId, List<TrainingOption> ordered) write,
  ) async {
    final shopId = _shopId;
    if (shopId == null || _busy || !_fresh(shopId)) return;
    final form = ref.read(trainingFormProvider(shopId)).requireValue;
    setState(() {
      _busy = true;
      _errorText = null;
    });
    String? error;
    try {
      await write(shopId, _ordered(form));
    } catch (e) {
      error = messageFor(e);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _errorText = error;
    });
  }

  bool get _blocked {
    final shopId = _shopId;
    return shopId == null || _busy || !_fresh(shopId);
  }

  Future<void> _toggle(int id, bool hidden) => _send((shopId, ordered) async {
    final option = ordered.where((o) => o.id == id).firstOrNull;
    if (option == null) return;
    await ref
        .read(trainingSettingsCommandsProvider)
        .setOption(shopId, option, hidden: hidden);
  });

  Future<void> _move(int id, {required bool up}) =>
      _send((shopId, ordered) async {
        final index = ordered.indexWhere((o) => o.id == id);
        if (index < 0) return;
        await ref
            .read(trainingSettingsCommandsProvider)
            .moveOption(shopId, ordered, index, up: up);
      });

  Future<void> _add() async {
    if (_blocked) return;
    final result = await showSettingNameSheet(
      context,
      title: AppStrings.trainingOptionAdd,
      initial: '',
    );
    if (result == null || result.isEmpty || !mounted) return;
    await _send((shopId, ordered) async {
      if (ordered.length >= _optionLimit) return;
      await ref
          .read(visitCommandsProvider)
          .addTrainingOption(shopId, list: widget.list, label: result);
    });
  }

  Future<void> _edit(TrainingOption option) async {
    if (_blocked) return;
    final result = await showOptionNameSheet(
      context,
      title: AppStrings.trainingOptionNameTitle,
      initial: option.label,
      removeLabel: option.code == null ? AppStrings.programDelete : null,
    );
    if (result == null || !mounted) return;
    if (result is SettingRemoveChosen) {
      final ok = await showSettingConfirmSheet(
        context,
        message: AppStrings.trainingOptionRemoveConfirm,
        confirmLabel: AppStrings.programDelete,
      );
      if (!ok || !mounted) return;
      await _send((shopId, ordered) async {
        final fresh = ordered.where((o) => o.id == option.id).firstOrNull;
        if (fresh == null || fresh.code != null) return;
        await ref
            .read(trainingSettingsCommandsProvider)
            .removeOption(shopId, option.id);
      });
    } else if (result is String) {
      await _send((shopId, ordered) async {
        final fresh = ordered.where((o) => o.id == option.id).firstOrNull;
        if (fresh == null || fresh.label == result) return;
        await ref
            .read(trainingSettingsCommandsProvider)
            .setOption(shopId, fresh, label: result);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final shopId = ref.watch(selectedShopIdProvider);
    final form = shopId == null
        ? const AsyncValue<TrainingForm>.loading()
        : ref.watch(trainingFormProvider(shopId));
    final canEdit = ref.watch(isOwnerProvider);
    // 맨 위 한 줄 — 굴러가는 목록 밖이라 긴 목록에서도 늘 보인다.
    final notice = canEdit ? _errorText : AppStrings.trainingSettingsOwnerOnly;
    return Scaffold(
      key: ScreenKeys.trainingOptions,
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
                  AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    const AppBackButton(),
                    const SizedBox(width: AppSpacing.sm),
                    Text(_title, style: AppTypography.titleKo),
                  ],
                ),
              ),
              if (notice != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    0,
                    AppSpacing.lg,
                    AppSpacing.md,
                  ),
                  child: Text(notice, style: AppTypography.caption),
                ),
              Expanded(
                child: AsyncBody<TrainingForm>(
                  value: form,
                  onRetry: () => ref.invalidate(trainingFormProvider(shopId!)),
                  builder: (data) => _body(_ordered(data), canEdit: canEdit),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(List<TrainingOption> items, {required bool canEdit}) {
    final atLimit = items.length >= _optionLimit;
    final idle = canEdit && !_busy;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        const Text(
          AppStrings.trainingOptionsHint,
          style: AppTypography.caption,
        ),
        const SizedBox(height: AppSpacing.md),
        if (items.isNotEmpty)
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++)
                  _row(items, i, idle: idle, canEdit: canEdit),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: AppStrings.trainingOptionAdd,
          onPressed: idle && !atLimit ? _add : null,
        ),
        if (atLimit)
          const Padding(
            padding: EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              AppStrings.trainingOptionLimit,
              style: AppTypography.caption,
            ),
          ),
      ],
    );
  }

  Widget _row(
    List<TrainingOption> items,
    int i, {
    required bool idle,
    required bool canEdit,
  }) {
    final o = items[i];
    return Row(
      key: ValueKey('option-${o.id}'),
      children: [
        Expanded(
          child: Pressable(
            onTap: idle ? () => _edit(o) : null,
            semanticLabel: o.label,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.centerLeft,
              child: Text(o.label, style: AppTypography.body),
            ),
          ),
        ),
        AppSwitch(
          value: !o.hidden,
          semanticLabel: o.label,
          onChanged: idle ? (on) => _toggle(o.id, !on) : null,
        ),
        const SizedBox(width: AppSpacing.sm),
        SettingMoveButtons(
          id: o.id,
          name: o.label,
          onUp: idle && i > 0 ? () => _move(o.id, up: true) : null,
          onDown: idle && i < items.length - 1
              ? () => _move(o.id, up: false)
              : null,
        ),
      ],
    );
  }
}
