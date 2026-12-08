from __future__ import annotations

from collections.abc import Sequence

from visit.adapter.outbound.orm.training_orm import (
    RecordFieldOrm,
    TrainingFieldOverrideOrm,
    TrainingOptionOrm,
    TrainingProgramOrm,
    TrainingProgramReactionOrm,
)
from visit.domain.entities.training import FieldSetting, Reaction, RecordField, TrainingOption, TrainingProgram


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


def to_program(orm: TrainingProgramOrm, baseline: Sequence[TrainingProgramReactionOrm]) -> TrainingProgram:
    return TrainingProgram(
        id=orm.id, shop_id=orm.shop_id, customer_id=orm.customer_id, pet_id=orm.pet_id, name=orm.name,
        goal=orm.goal, background=orm.background, started_on=orm.started_on, ended_on=orm.ended_on,
        end_note=orm.end_note, baseline=tuple(Reaction(option_id=r.option_id, level=r.level) for r in baseline),
        version=orm.version,
    )
