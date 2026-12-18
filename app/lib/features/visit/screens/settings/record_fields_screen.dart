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
import '../../../../design/widgets/pressable.dart';
import '../../../../l10n/app_strings.dart';
import '../../../auth/state/shop_selection.dart';
import '../../api/record_models.dart';
import '../../api/training_models.dart';
import '../../state/training_settings_commands.dart';
import '../../state/visit_providers.dart';
import 'training_settings_sheets.dart';

const _fieldLimit = 20;

/// 설정 → 교육 기록 → 매장이 더한 칸(미용 부분·교육 부분, ⑰-3c). 칸을 더하고 고치고 지우고 ▲▼ 로 옮긴다.
/// 칸의 종류는 만들 때만 고른다. 쓰기는 한 번에 하나이고, 시트가 닫힌 뒤에는 **보내는 때** 읽은 양식에서
/// 칸을 다시 찾아 보낸다. 바꾸는 것은 사장만이고 직원에게는 읽기 전용이다.
class RecordFieldsScreen extends ConsumerStatefulWidget {
  const RecordFieldsScreen({super.key, required this.section});

  final FieldSection section;

  @override
  ConsumerState<RecordFieldsScreen> createState() => _RecordFieldsScreenState();
}

class _RecordFieldsScreenState extends ConsumerState<RecordFieldsScreen> {
  bool _busy = false;
  String? _errorText;

  int? get _shopId => ref.read(selectedShopIdProvider);

  String get _title => widget.section == FieldSection.grooming
      ? AppStrings.recordFieldsGrooming
      : AppStrings.recordFieldsTraining;

  bool _fresh(int shopId) {
    final form = ref.read(trainingFormProvider(shopId));
    return !form.isLoading && !form.hasError;
  }

  bool get _blocked {
    final shopId = _shopId;
    return shopId == null || _busy || !_fresh(shopId);
  }

  /// 보이는 차례 — `position` 다음 `id`.
  List<RecordField> _ordered(TrainingForm form) {
    final items = widget.section == FieldSection.grooming
        ? form.groomingFields
        : form.trainingFields;
    return [...items]
      ..sort((a, b) {
        final byPosition = a.position.compareTo(b.position);
        return byPosition != 0 ? byPosition : a.id.compareTo(b.id);
      });
  }

  Future<void> _send(
    Future<void> Function(int shopId, List<RecordField> ordered) write,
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

  Future<void> _move(int id, {required bool up}) =>
      _send((shopId, ordered) async {
        final index = ordered.indexWhere((f) => f.id == id);
        if (index < 0) return;
        await ref
            .read(trainingSettingsCommandsProvider)
            .moveRecordField(shopId, ordered, index, up: up);
      });

  Future<void> _add() async {
    if (_blocked) return;
    final result = await showRecordFieldSheet(context);
    if (result == null || result.remove || !mounted) return;
    await _send((shopId, ordered) async {
      if (ordered.length >= _fieldLimit) return;
      await ref
          .read(trainingSettingsCommandsProvider)
          .addRecordField(
            shopId,
            section: widget.section,
            kind: result.kind,
            label: result.label,
            unit: result.unit,
            reportVisible: result.reportVisible,
          );
    });
  }

  Future<void> _edit(RecordField field) async {
    if (_blocked) return;
    final result = await showRecordFieldSheet(context, initial: field);
    if (result == null || !mounted) return;
    if (result.remove) {
      final ok = await showSettingConfirmSheet(
        context,
        message: AppStrings.recordFieldRemoveConfirm,
        confirmLabel: AppStrings.programDelete,
      );
      if (!ok || !mounted) return;
      await _send((shopId, ordered) async {
        if (!ordered.any((f) => f.id == field.id)) return;
        await ref
            .read(trainingSettingsCommandsProvider)
            .removeRecordField(shopId, field.id);
      });
      return;
    }
    await _send((shopId, ordered) async {
      final fresh = ordered.where((f) => f.id == field.id).firstOrNull;
      if (fresh == null) return;
      await ref
          .read(trainingSettingsCommandsProvider)
          .setRecordField(
            shopId,
            fresh,
            label: result.label,
            unit: result.unit,
            clearUnit: result.unit == null,
            reportVisible: result.reportVisible,
          );
    });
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
      key: ScreenKeys.recordFields,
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

  Widget _body(List<RecordField> items, {required bool canEdit}) {
    final atLimit = items.length >= _fieldLimit;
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
          AppStrings.trainingRecordFieldsHint,
          style: AppTypography.caption,
        ),
        const SizedBox(height: AppSpacing.md),
        if (items.isNotEmpty)
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++) _row(items, i, idle),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: AppStrings.recordFieldAdd,
          onPressed: idle && !atLimit ? _add : null,
        ),
        if (atLimit)
          const Padding(
            padding: EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              AppStrings.recordFieldLimit,
              style: AppTypography.caption,
            ),
          ),
      ],
    );
  }

  Widget _row(List<RecordField> items, int i, bool idle) {
    final f = items[i];
    return Row(
      key: ValueKey('record-field-${f.id}'),
      children: [
        Expanded(
          child: Pressable(
            onTap: idle ? () => _edit(f) : null,
            semanticLabel: f.label,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(f.label, style: AppTypography.body),
                  Text(
                    AppStrings.recordFieldMeta(f.kind.name, unit: f.unit),
                    style: AppTypography.caption,
                  ),
                  if (f.reportVisible)
                    const Text(AppStrings.recordFieldReportShown, style: AppTypography.caption),
                ],
              ),
            ),
          ),
        ),
        SettingMoveButtons(
          id: f.id,
          name: f.label,
          onUp: idle && i > 0 ? () => _move(f.id, up: true) : null,
          onDown: idle && i < items.length - 1
              ? () => _move(f.id, up: false)
              : null,
        ),
      ],
    );
  }
}
