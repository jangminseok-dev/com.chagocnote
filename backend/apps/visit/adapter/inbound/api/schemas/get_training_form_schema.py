from __future__ import annotations

from pydantic import BaseModel

from visit.app.dtos.get_training_form_dto import FieldSettingView, TrainingFormView
from visit.domain.entities.training import ACTIVITY, GROOMING, SITUATION, TRAINING, RecordField, TrainingOption
from visit.domain.services.training_form import Level


class LevelSchema(BaseModel):
    value: int
    name: str
    text: str

    @classmethod
    def of(cls, level: Level) -> LevelSchema:
        return cls(value=level.value, name=level.name, text=level.text)


class FieldSettingSchema(BaseModel):
    code: str
    label: str            # 매장이 바꾼 이름(없으면 기본 이름)
    default_label: str
    hidden: bool
    hideable: bool        # 끌 수 있는 칸인가
    report_visible: bool  # 알림장에 나가는가
    reportable: bool      # 알림장에 켤 수 있는 칸인가

    @classmethod
    def of(cls, view: FieldSettingView) -> FieldSettingSchema:
        return cls(code=view.code, label=view.label, default_label=view.default_label, hidden=view.hidden,
                   hideable=view.hideable, report_visible=view.report_visible, reportable=view.reportable)


class TrainingFieldsSchema(BaseModel):
    fields: list[FieldSettingSchema]

    @classmethod
    def of(cls, views: tuple[FieldSettingView, ...]) -> TrainingFieldsSchema:
        return cls(fields=[FieldSettingSchema.of(v) for v in views])


class TrainingOptionSchema(BaseModel):
    id: int
    code: str | None   # 기본 항목만 있다
    label: str
    position: int
    hidden: bool

    @classmethod
    def of(cls, option: TrainingOption) -> TrainingOptionSchema:
        return cls(id=option.id, code=option.code, label=option.label, position=option.position,
                   hidden=option.hidden)


class RecordFieldSchema(BaseModel):
    id: int
    label: str
    kind: str
    unit: str | None
    report_visible: bool
    position: int

    @classmethod
    def of(cls, field: RecordField) -> RecordFieldSchema:
        return cls(id=field.id, label=field.label, kind=field.kind, unit=field.unit,
                   report_visible=field.report_visible, position=field.position)


class TrainingOptionsSchema(BaseModel):
    activity: list[TrainingOptionSchema]
    situation: list[TrainingOptionSchema]


class RecordFieldsSchema(BaseModel):
    grooming: list[RecordFieldSchema]
    training: list[RecordFieldSchema]


class TrainingFormSchema(BaseModel):
    levels: list[LevelSchema]
    fields: list[FieldSettingSchema]
    options: TrainingOptionsSchema
    record_fields: RecordFieldsSchema

    @classmethod
    def of(cls, view: TrainingFormView) -> TrainingFormSchema:
        def options(name: str) -> list[TrainingOptionSchema]:
            return [TrainingOptionSchema.of(o) for o in view.options[name]]

        def fields(name: str) -> list[RecordFieldSchema]:
            return [RecordFieldSchema.of(f) for f in view.record_fields[name]]

        return cls(
            levels=[LevelSchema.of(level) for level in view.levels],
            fields=[FieldSettingSchema.of(f) for f in view.fields],
            options=TrainingOptionsSchema(activity=options(ACTIVITY), situation=options(SITUATION)),
            record_fields=RecordFieldsSchema(grooming=fields(GROOMING), training=fields(TRAINING)),
        )
