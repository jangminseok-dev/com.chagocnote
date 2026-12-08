from __future__ import annotations

from visit.adapter.outbound.orm.training_orm import RecordFieldOrm, TrainingFieldOverrideOrm, TrainingOptionOrm
from visit.domain.entities.training import FieldSetting, RecordField, TrainingOption


def to_option(orm: TrainingOptionOrm) -> TrainingOption:
    return TrainingOption(
        id=orm.id, list=orm.list, code=orm.code, label=orm.label, position=orm.position, hidden=orm.hidden,
        removed=orm.removed_at is not None,
    )


def to_field(orm: RecordFieldOrm) -> RecordField:
    return RecordField(
        id=orm.id, section=orm.section, label=orm.label, kind=orm.kind, unit=orm.unit,
        report_visible=orm.report_visible, position=orm.position, removed=orm.removed_at is not None,
    )


def to_setting(orm: TrainingFieldOverrideOrm) -> FieldSetting:
    return FieldSetting(code=orm.code, label=orm.label, hidden=orm.hidden, report_visible=orm.report_visible)
