from __future__ import annotations

from visit.adapter.outbound.orm.training_orm import (
    VisitRecordFieldValueOrm,
    VisitTrainingActivityOrm,
    VisitTrainingReactionOrm,
    VisitTrainingRecordOrm,
)
from visit.adapter.outbound.orm.visit_orm import VisitRecordItemOrm, VisitRecordMediaOrm, VisitRecordOrm
from visit.domain.entities.training import FieldValue, Reaction, TrainingRecord
from visit.domain.entities.visit_record import RecordItem, RecordMedia, VisitRecord


def to_training(
    row: VisitTrainingRecordOrm, activities: list[VisitTrainingActivityOrm],
    reactions: list[VisitTrainingReactionOrm],
) -> TrainingRecord:
    return TrainingRecord(
        program_id=row.program_id, goal=row.goal, activity_ids=tuple(a.option_id for a in activities),
        reactions=tuple(Reaction(option_id=r.option_id, level=r.level) for r in reactions),
        tension=row.tension, stopped=row.stopped, note=row.note, next_plan=row.next_plan, homework=row.homework,
    )


def to_field_value(row: VisitRecordFieldValueOrm) -> FieldValue:
    return FieldValue(field_id=row.field_id, text=row.text_value, number=row.number_value, checked=row.bool_value)


def to_record(
    row: VisitRecordOrm, items: list[VisitRecordItemOrm], media: list[VisitRecordMediaOrm],
    training: TrainingRecord | None = None, field_values: tuple[FieldValue, ...] = (),
) -> VisitRecord:
    return VisitRecord(
        visit_id=row.visit_id, weight_kg=row.weight_kg, care_note=row.care_note, internal_note=row.internal_note,
        payment_method=row.payment_method, total_amount=row.total_amount,
        items=tuple(RecordItem(menu_id=i.menu_id, amount=i.amount) for i in items),
        media=tuple(RecordMedia(media_id=m.media_id, kind=m.kind, phase=m.phase, sort_order=m.sort_order,
                                hidden=m.hidden_from_report) for m in media),
        version=row.version, created_by_member_id=row.created_by_member_id,
        updated_by_member_id=row.updated_by_member_id, training=training, field_values=field_values,
    )
