import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/error/async_body.dart';
import '../../../../core/error/error_messages.dart';
import '../../../../core/router/screen_keys.dart';
import '../../../../design/app_theme.dart';
import '../../../../design/tokens/app_colors.dart';
import '../../../../design/tokens/app_spacing.dart';
import '../../../../design/tokens/app_typography.dart';
import '../../../../design/widgets/app_back_button.dart';
import '../../../../design/widgets/app_card.dart';
import '../../../../design/widgets/app_switch.dart';
import '../../../../design/widgets/pressable.dart';
import '../../../../l10n/app_strings.dart';
import '../../../auth/state/shop_selection.dart';
import '../../api/training_models.dart';
import '../../state/training_settings_commands.dart';
import '../../state/visit_providers.dart';
import 'training_settings_sheets.dart';

/// 설정 → 교육 기록(⑰-3c 설계 3절, 첫 단계) — 기본 칸 아홉의 끄기·이름, 긴장 정도 단계, 고르는 목록과
/// 매장이 더한 칸으로 가는 줄, 알림장 설정으로 가는 줄.
///
/// 기본 칸 쓰기는 방금 읽은 양식의 아홉 칸에서 한 칸만 바꿔 통째로 보낸다. 낙관적으로 그리지 않고 다시 읽은
/// 값으로 그린다. 보내는 중·다시 읽는 중·다시 읽기 실패(이전 값)일 때 누른 것은 받지 않는다. 바꾸는 것은
/// 사장만이고 직원에게는 읽기 전용이다(목록 줄은 들어가 볼 수 있다).
class TrainingSettingsScreen extends ConsumerStatefulWidget {
  const TrainingSettingsScreen({super.key});

  @override
  ConsumerState<TrainingSettingsScreen> createState() =>
      _TrainingSettingsScreenState();
}

class _TrainingSettingsScreenState
    extends ConsumerState<TrainingSettingsScreen> {
  bool _busy = false;
  String? _errorText;

  int? get _shopId => ref.read(selectedShopIdProvider);

  /// 방금 읽은 양식인가 — 다시 읽는 중이나 다시 읽기 실패(이전 값)면 아니다.
  bool _fresh(int shopId) {
    final form = ref.read(trainingFormProvider(shopId));
    return !form.isLoading && !form.hasError;
  }

  /// 기본 칸 하나를 바꿔 보낸다. 아홉 칸은 **보내는 때** 읽은 양식에서 가져온다 — 시트를 연 사이 양식이
  /// 다시 읽혔어도 옛 값으로 다른 칸을 덮지 않는다.
  Future<void> _setField(
    String code, {
    String? label,
    bool resetLabel = false,
    bool? hidden,
  }) => _send((id, form) {
    if (!form.fields.containsKey(code)) return Future.value();
    return ref
        .read(trainingSettingsCommandsProvider)
        .setField(
          id,
          form,
          code,
          label: label,
          resetLabel: resetLabel,
          hidden: hidden,
        );
  });

  Future<void> _send(
    Future<void> Function(int shopId, TrainingForm form) write,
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
      await write(shopId, form);
    } catch (e) {
      error = messageFor(e);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _errorText = error;
    });
  }

  Future<void> _rename(TrainingFieldSetting f) async {
    final shopId = _shopId;
    if (shopId == null || _busy || !_fresh(shopId)) return;
    final renamed = f.label != f.defaultLabel;
    final result = await showSettingNameSheet(
      context,
      title: AppStrings.trainingFieldNameTitle,
      initial: f.label,
      defaultLabel: renamed ? f.defaultLabel : null,
      resetLabel: renamed ? AppStrings.trainingFieldNameReset : null,
    );
    if (result == null || !mounted) return;
    await _setField(
      f.code,
      label: result.isEmpty ? null : result,
      resetLabel: result.isEmpty,
    );
  }

  @override
  Widget build(BuildContext context) {
    final shopId = ref.watch(selectedShopIdProvider);
    final form = shopId == null
        ? const AsyncValue<TrainingForm>.loading()
        : ref.watch(trainingFormProvider(shopId));
    final canEdit = ref.watch(isOwnerProvider);
    final notice = canEdit ? _errorText : AppStrings.trainingSettingsOwnerOnly;
    return Scaffold(
      key: ScreenKeys.trainingSettings,
      body: AppBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    AppBackButton(),
                    SizedBox(width: AppSpacing.sm),
                    Text(
                      AppStrings.trainingSettingsTitle,
                      style: AppTypography.titleKo,
                    ),
                  ],
                ),
              ),
              // 맨 위 한 줄 — 직원에게는 읽기 전용 안내, 사장에게는 마지막 실패 문구. 굴러가지 않는 머리
              // 아래에 두어 긴 목록 아래에서 눌러도 까닭이 화면 안에 보인다. 읽은 뒤에만 보인다.
              if (form.hasValue && notice != null)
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
                  onRetry: () =>
                      ref.invalidate(trainingFormProvider(shopId!)),
                  builder: (data) => _body(data, canEdit: canEdit),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(TrainingForm form, {required bool canEdit}) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        const Text(
          AppStrings.trainingFieldsSection,
          style: AppTypography.caption,
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          child: Column(
            children: [
              for (final f in form.fieldList) _fieldRow(f, canEdit),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        const Text(
          AppStrings.trainingFieldsHint,
          style: AppTypography.caption,
        ),
        const SizedBox(height: AppSpacing.xl),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: _NavRow(
            label: AppStrings.trainingLevelsRow,
            onTap: () => showTrainingLevelsSheet(context, form.levels),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        const Text(
          AppStrings.trainingListsSection,
          style: AppTypography.caption,
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Column(
            children: [
              _NavRow(
                label: AppStrings.trainingCountLine(
                  AppStrings.trainingListActivity,
                  form.activities.length,
                ),
                onTap: () => context.push('/settings/training/options/activity'),
              ),
              _NavRow(
                label: AppStrings.trainingCountLine(
                  AppStrings.trainingListSituation,
                  form.situations.length,
                ),
                onTap: () =>
                    context.push('/settings/training/options/situation'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        const Text(
          AppStrings.trainingRecordFieldsSection,
          style: AppTypography.caption,
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Column(
            children: [
              _NavRow(
                label: AppStrings.recordFieldsCountLine(
                  AppStrings.recordFieldsGrooming,
                  form.groomingFields.length,
                ),
                onTap: () =>
                    context.push('/settings/training/fields/grooming'),
              ),
              _NavRow(
                label: AppStrings.recordFieldsCountLine(
                  AppStrings.recordFieldsTraining,
                  form.trainingFields.length,
                ),
                onTap: () =>
                    context.push('/settings/training/fields/training'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: _NavRow(
            label: AppStrings.trainingReportLinkRow,
            onTap: () => context.push('/settings/report'),
          ),
        ),
      ],
    );
  }

  /// 이름(누르면 이름 시트)과 스위치 한 줄. `program` 은 끌 수 없어 스위치가 없다. 바꾼 이름이면 그 아래에
  /// 기본 이름을 적는다.
  Widget _fieldRow(TrainingFieldSetting f, bool canEdit) {
    return Row(
      children: [
        Expanded(
          child: Pressable(
            onTap: canEdit ? () => _rename(f) : null,
            semanticLabel: f.label,
            child: Container(
              key: ValueKey('training-field-${f.code}'),
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(f.label, style: AppTypography.body),
                  if (f.label != f.defaultLabel)
                    Text(
                      AppStrings.trainingFieldDefaultName(f.defaultLabel),
                      style: AppTypography.caption,
                    ),
                ],
              ),
            ),
          ),
        ),
        if (f.hideable)
          AppSwitch(
            value: !f.hidden,
            semanticLabel: f.label,
            onChanged: canEdit
                ? (on) => _setField(f.code, hidden: !on)
                : null,
          ),
      ],
    );
  }
}

/// 글자와 `>` 만 있는 누를 줄(높이 44 이상).
class _NavRow extends StatelessWidget {
  const _NavRow({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
    );
  }
}
