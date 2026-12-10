import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/error_messages.dart';
import '../../../../design/tokens/app_spacing.dart';
import '../../../../design/tokens/app_typography.dart';
import '../../../../design/widgets/app_card.dart';
import '../../../../design/widgets/app_error_retry.dart';
import '../../../../design/widgets/app_switch.dart';
import '../../../../l10n/app_strings.dart';
import '../../api/training_models.dart';
import '../../state/training_settings_commands.dart';
import '../../state/training_settings_rules.dart';
import '../../state/visit_providers.dart';
import '../report_training_part.dart';

/// 알림장에 나갈 수 있는 기본 칸 일곱 — 웹의 줄 순서. 메모·다음에 할 것은 매장만 본다.
const _reportCodes = [
  fieldProgram,
  fieldGoal,
  fieldActivities,
  fieldTension,
  fieldReactions,
  fieldStopped,
  fieldHomework,
];

/// 알림장 설정의 `교육`(⑰-3c 설계 8절) — 보호자의 알림장에 나갈 교육 줄과 매장 칸을 켜고 끄고, 켠 대로
/// 보호자가 받는 모습을 본보기 글로 본다.
///
/// 양식은 알림장 설정과 따로 읽는다. 읽지 못하면 이 구역만 한 줄 다시 시도다. 스위치는 누르면 바로 보내고
/// (기본 칸은 아홉 칸을 통째로 — 한 칸만 바꾼다) 다시 읽은 값으로 그린다. 보내는 중·다시 읽는 중·다시 읽기
/// 실패(이전 값)일 때 누른 것은 받지 않는다. 기록에서 끈 칸은 켜고 끌 수 없다. 사장만 바꾼다.
class ReportTrainingSection extends ConsumerStatefulWidget {
  const ReportTrainingSection({
    super.key,
    required this.shopId,
    required this.canEdit,
  });

  final int shopId;
  final bool canEdit;

  @override
  ConsumerState<ReportTrainingSection> createState() =>
      _ReportTrainingSectionState();
}

class _ReportTrainingSectionState extends ConsumerState<ReportTrainingSection> {
  bool _busy = false;
  String? _error;

  /// 기본 칸 하나의 알림장 값을 바꿔 보낸다. 아홉 칸은 **보내는 때** 읽은 양식에서 가져온다.
  Future<void> _setField(String code, bool on) => _send((form) {
    if (!form.fields.containsKey(code)) return Future.value();
    return ref
        .read(trainingSettingsCommandsProvider)
        .setField(widget.shopId, form, code, reportVisible: on);
  });

  /// 매장 칸 하나의 알림장 값을 바꿔 보낸다. 칸은 보내는 때 읽은 양식에서 ID 로 다시 찾고, 없으면 보내지 않는다.
  Future<void> _setRecordField(int id, bool on) => _send((form) {
    for (final f in [...form.groomingFields, ...form.trainingFields]) {
      if (f.id == id) {
        return ref
            .read(trainingSettingsCommandsProvider)
            .setRecordField(widget.shopId, f, reportVisible: on);
      }
    }
    return Future.value();
  });

  Future<void> _send(Future<void> Function(TrainingForm form) write) async {
    if (_busy) return;
    // 방금 읽은 양식이 아니면(다시 읽는 중, 다시 읽기 실패로 이전 내용) 누르지 않은 것으로 친다 — 낡은 값
    // 위에 덮어 보내면 방금 바꾼 칸이 되돌아간다. 값은 build 때 잡은 것이 아니라 지금 읽는다.
    final async = ref.read(trainingFormProvider(widget.shopId));
    if (async.isLoading || async.hasError) return;
    final form = async.requireValue;
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      await write(form);
    } catch (e) {
      error = messageFor(e);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final form = ref.watch(trainingFormProvider(widget.shopId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          AppStrings.reportTrainingSection,
          style: AppTypography.caption,
        ),
        const SizedBox(height: AppSpacing.sm),
        // 다시 읽기가 실패하면 앞서 읽은 값이 남아 있다 — 낡은 값을 보이지 않게 실패를 먼저 본다.
        if (form.hasError && !form.isLoading)
          AppErrorRetry.row(
            message: loadMessageFor(form.error!),
            onRetry: () => ref.invalidate(trainingFormProvider(widget.shopId)),
          )
        else if (form.value case final value?)
          _body(value)
        else
          const SizedBox(height: 44),
      ],
    );
  }

  Widget _body(TrainingForm form) {
    final fields = [
      for (final code in _reportCodes)
        if (form.fields[code] case final f? when f.reportable) f,
    ];
    final preview = sampleTrainingOf(form);
    final hasPreview = preview.training != null || preview.extras.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final f in fields)
                _row(
                  f.label,
                  on: f.reportVisible,
                  disabled: f.hidden,
                  onChanged: (on) => _setField(f.code, on),
                ),
              for (final (name, list) in [
                (AppStrings.recordSectionGrooming, form.groomingFields),
                (AppStrings.recordSectionTraining, form.trainingFields),
              ])
                if (list.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Text(name, style: AppTypography.caption),
                  ),
                  for (final f in list)
                    _row(
                      f.label,
                      on: f.reportVisible,
                      onChanged: (on) => _setRecordField(f.id, on),
                    ),
                ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        const Text(
          AppStrings.reportTrainingInternalNote,
          style: AppTypography.caption,
        ),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(_error!, style: AppTypography.caption),
        ],
        const SizedBox(height: AppSpacing.md),
        const Text(
          AppStrings.reportGuardianSees,
          style: AppTypography.caption,
        ),
        if (hasPreview)
          ReportTrainingPart(
            key: const ValueKey('report-training-preview'),
            training: preview.training,
            extras: preview.extras,
          )
        else
          const Padding(
            padding: EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              AppStrings.reportTrainingPreviewOff,
              style: AppTypography.caption,
            ),
          ),
      ],
    );
  }

  /// 이름·스위치 한 줄. [disabled](기록에서 끈 칸)면 눌리지 않고 까닭을 적는다.
  Widget _row(
    String label, {
    required bool on,
    required ValueChanged<bool> onChanged,
    bool disabled = false,
  }) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 이름은 스위치가 읽는다 — 글자를 한 번 더 읽지 않게 뺀다.
            ExcludeSemantics(child: Text(label, style: AppTypography.body)),
            if (disabled)
              const Text(
                AppStrings.reportTrainingFieldHidden,
                style: AppTypography.caption,
              ),
          ],
        ),
      ),
      AppSwitch(
        value: on,
        semanticLabel: label,
        onChanged: widget.canEdit && !disabled ? onChanged : null,
      ),
    ],
  );
}
