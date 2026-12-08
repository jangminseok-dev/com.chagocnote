"""기록 응답 모양 — 기록 쓰기·덧붙이기·방문 상세가 함께 쓴다(app 의 record_view_dto 와 짝)."""
from __future__ import annotations

from pydantic import BaseModel

from visit.app.dtos.record_view_dto import RecordView


class RecordItemSchema(BaseModel):
    menu_id: int
    name: str
    amount: int


class RecordMediaSchema(BaseModel):
    media_id: int
    kind: str                 # photo · video
    phase: str                # before · after
    sort_order: int
    original_url: str
    display_url: str | None   # 영상이면 None
    thumb_url: str            # 영상이면 포스터
    width: int
    height: int
    duration_seconds: int | None


class OptionSchema(BaseModel):
    id: int
    label: str


class ReactionSchema(BaseModel):
    option_id: int
    label: str
    level: int


class TrainingSchema(BaseModel):
    program_id: int | None
    program_title: str | None
    session_no: int | None
    goal: str | None
    activities: list[OptionSchema]
    reactions: list[ReactionSchema]
    tension: int | None       # 0 과 None 은 다르다
    stopped: bool
    note: str | None
    next_plan: str | None
    homework: str | None


class FieldValueSchema(BaseModel):
    field_id: int
    section: str              # grooming · training
    label: str
    kind: str                 # text · number · check
    unit: str | None
    text: str | None
    number: float | None      # JSON 숫자로 내보낸다(몸무게와 같은 관례)
    checked: bool | None


class RecordSchema(BaseModel):
    visit_id: int
    weight_kg: float | None   # JSON 숫자로 내보낸다(customer 와 같은 관례)
    care_note: str | None
    internal_note: str | None
    payment_method: str | None
    total_amount: int | None
    items: list[RecordItemSchema]
    media: list[RecordMediaSchema]
    version: int              # 다음 PUT 에 그대로 보낸다
    training: TrainingSchema | None = None   # ⑰ 있으면 교육 부분이 열려 있는 것이다
    field_values: list[FieldValueSchema] = []

    @classmethod
    def of(cls, view: RecordView) -> RecordSchema:
        return cls.model_validate(view, from_attributes=True)
