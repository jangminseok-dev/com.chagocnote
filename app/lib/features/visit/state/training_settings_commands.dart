import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/state/shop_scoped.dart';
import '../api/record_models.dart';
import '../api/training_models.dart';
import '../api/visit_api.dart';
import 'training_settings_rules.dart';
import 'report_providers.dart';
import 'visit_providers.dart';

/// 교육 기록 설정 쓰기(⑰-3c). 낙관적으로 그리지 않는다 — **성공하든 실패하든** 양식을 다시 읽게 해
/// 화면은 서버가 지금 가진 값을 그린다. 항목 더하기는 `VisitCommands.addTrainingOption` 이다.
class TrainingSettingsCommands {
  TrainingSettingsCommands(this._ref);

  final Ref _ref;

  VisitApi get _api => _ref.read(visitApiProvider);

  Future<T> _write<T>(int shopId, Future<T> Function() call) async {
    try {
      return await runShopScoped(_ref, call);
    } finally {
      _ref.invalidate(trainingFormProvider(shopId));
      // 알림장 미리보기도 설정을 따라간다(앱 CLAUDE.md — 설정 바꾸기 → 설정·미리보기 무효화).
      _ref.invalidate(visitReportProvider);
    }
  }

  /// [form] 의 아홉 칸에서 [code] 칸만 바꿔 통째로 보낸다(보내지 않은 칸은 기본값으로 돌아간다).
  /// [resetLabel] 이면 그 칸의 이름은 기본 이름으로 돌아간다.
  Future<void> setField(
    int shopId,
    TrainingForm form,
    String code, {
    String? label,
    bool resetLabel = false,
    bool? hidden,
    bool? reportVisible,
  }) => _write(
    shopId,
    () => _api.updateTrainingFields(shopId, [
      for (final f in form.fieldList)
        if (f.code == code)
          f.copyWith(
            label: resetLabel ? f.defaultLabel : label,
            hidden: hidden,
            reportVisible: reportVisible,
          )
        else
          f,
    ]),
  );

  Future<void> setOption(
    int shopId,
    TrainingOption option, {
    String? label,
    bool? hidden,
  }) => _write(
    shopId,
    () => _api.updateTrainingOption(
      shopId,
      option.id,
      label: label ?? option.label,
      position: option.position,
      hidden: hidden ?? option.hidden,
    ),
  );

  /// [ordered] 의 [index] 를 옮긴다 — 값이 바뀌는 것만 차례로 보내고, 하나가 실패하면 거기서 던진다.
  Future<void> moveOption(
    int shopId,
    List<TrainingOption> ordered,
    int index, {
    required bool up,
  }) => _write(shopId, () async {
    for (final (option, position) in renumbered(
      ordered,
      index,
      up: up,
      positionOf: (o) => o.position,
    )) {
      await _api.updateTrainingOption(
        shopId,
        option.id,
        label: option.label,
        position: position,
        hidden: option.hidden,
      );
    }
  });

  Future<void> removeOption(int shopId, int optionId) =>
      _write(shopId, () => _api.removeTrainingOption(shopId, optionId));

  Future<RecordField> addRecordField(
    int shopId, {
    required FieldSection section,
    required FieldKind kind,
    required String label,
    String? unit,
    bool reportVisible = false,
  }) => _write(
    shopId,
    () => _api.addRecordField(
      shopId,
      section: section,
      kind: kind,
      label: label,
      unit: unit,
      reportVisible: reportVisible,
    ),
  );

  Future<void> setRecordField(
    int shopId,
    RecordField field, {
    String? label,
    String? unit,
    bool clearUnit = false,
    bool? reportVisible,
  }) => _write(
    shopId,
    () => _api.updateRecordField(
      shopId,
      field.id,
      label: label ?? field.label,
      unit: clearUnit ? null : (unit ?? field.unit),
      reportVisible: reportVisible ?? field.reportVisible,
      position: field.position,
    ),
  );

  Future<void> moveRecordField(
    int shopId,
    List<RecordField> ordered,
    int index, {
    required bool up,
  }) => _write(shopId, () async {
    for (final (field, position) in renumbered(
      ordered,
      index,
      up: up,
      positionOf: (f) => f.position,
    )) {
      await _api.updateRecordField(
        shopId,
        field.id,
        label: field.label,
        unit: field.unit,
        reportVisible: field.reportVisible,
        position: position,
      );
    }
  });

  Future<void> removeRecordField(int shopId, int fieldId) =>
      _write(shopId, () => _api.removeRecordField(shopId, fieldId));
}

final trainingSettingsCommandsProvider = Provider<TrainingSettingsCommands>(
  (ref) => TrainingSettingsCommands(ref),
);
