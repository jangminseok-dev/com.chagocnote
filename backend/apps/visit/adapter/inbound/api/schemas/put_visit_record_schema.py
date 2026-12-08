from __future__ import annotations

from decimal import Decimal
from typing import Annotated, Literal

from pydantic import AfterValidator, BaseModel, Field, StrictBool, StrictInt, StringConstraints, field_validator

from visit.adapter.inbound.api.schemas.register_visit_schema import EntityId
from visit.adapter.inbound.api.schemas.text_validators import reject_control_chars
from visit.domain.entities.training import FieldValue, Reaction, TrainingRecord
from visit.domain.entities.visit_record import RecordItem
from visit.domain.value_objects.record_input import MediaPlacement, RecordInput

Amount = Annotated[StrictInt, Field(ge=0, le=100_000_000)]
Note = Annotated[
    str, StringConstraints(strip_whitespace=True, max_length=1000),
    AfterValidator(lambda v: reject_control_chars(v, allow_newline=True)),
] | None


OneLine300 = Annotated[
    str, StringConstraints(strip_whitespace=True, max_length=300), AfterValidator(reject_control_chars),
] | None
Memo500 = Annotated[
    str, StringConstraints(strip_whitespace=True, max_length=500),
    AfterValidator(lambda v: reject_control_chars(v, allow_newline=True)),
] | None
Level = Annotated[StrictInt, Field(ge=0, le=5)]


class ReactionInput(BaseModel):
    option_id: EntityId
    level: Level


class TrainingInput(BaseModel):
    """기록의 교육 부분(⑰). 있으면(칸이 다 비어도) 교육 부분이 열려 있는 것이다. 목표·다음에 할 것은 줄바꿈을 막는다."""

    program_id: EntityId | None = None
    goal: OneLine300 = None
    note: Note = None
    next_plan: OneLine300 = None
    homework: Memo500 = None
    activity_ids: Annotated[list[EntityId], Field(max_length=20)] = []
    reactions: Annotated[list[ReactionInput], Field(max_length=20)] = []
    tension: Level | None = None
    stopped: StrictBool = False

    def to_entity(self) -> TrainingRecord:
        # 빈 글(공백만인 것도 — 앞뒤 공백은 이미 걷혔다)은 None 이다. 매장 칸의 글 값과 같다.
        return TrainingRecord(
            program_id=self.program_id, goal=self.goal or None, activity_ids=tuple(self.activity_ids),
            reactions=tuple(Reaction(option_id=r.option_id, level=r.level) for r in self.reactions),
            tension=self.tension, stopped=self.stopped, note=self.note or None, next_plan=self.next_plan or None,
            homework=self.homework or None,
        )


class FieldValueInput(BaseModel):
    """매장 칸의 값. 빈 글은 None 으로 한다 — 종류에 맞는 칸 하나만 채운다(도메인이 본다)."""

    field_id: EntityId
    text: Annotated[
        str, StringConstraints(strip_whitespace=True, max_length=200), AfterValidator(reject_control_chars),
        AfterValidator(lambda v: v or None),
    ] | None = None
    number: Annotated[
        Decimal, Field(ge=0, le=99999, decimal_places=1, allow_inf_nan=False)
    ] | None = None
    checked: StrictBool | None = None

    def to_entity(self) -> FieldValue:
        return FieldValue(field_id=self.field_id, text=self.text, number=self.number, checked=self.checked)


class RecordItemInput(BaseModel):
    menu_id: EntityId
    amount: Amount


class MediaPlacementInput(BaseModel):
    media_id: EntityId
    phase: Literal["before", "after"]
    sort_order: Annotated[StrictInt, Field(ge=0, le=99)]


class PutVisitRecordRequestSchema(BaseModel):
    """기록 전체 교체. 비운 칸은 지운다. version 은 기록이 없으면 보내지 않고, 있으면 읽은 버전을 보낸다.
    training·field_values 는 키가 없으면 지금 값을 두고, null·[] 이면 지운다(⑰, 결정 기록 020).

    같은 메뉴를 두 번 적으면 422 RECORD_ITEM_DUPLICATE(도메인), 같은 미디어·같은 자리를 두 번 보내면 422 VALIDATION_ERROR.
    """

    version: Annotated[StrictInt, Field(ge=1, le=2_147_483_647)] | None = None
    weight_kg: Annotated[Decimal, Field(ge=Decimal("0.1"), le=Decimal("999.9"), max_digits=4, decimal_places=1)] | None = None
    care_note: Note = None
    internal_note: Note = None
    payment_method: Literal["card", "cash", "transfer"] | None = None
    total_amount: Amount | None = None
    items: Annotated[list[RecordItemInput], Field(max_length=30)] = []
    media: Annotated[list[MediaPlacementInput], Field(max_length=33)] = []
    training: TrainingInput | None = None
    field_values: Annotated[list[FieldValueInput], Field(max_length=40)] = []

    @field_validator("media")
    @classmethod
    def _media_unique(cls, media: list[MediaPlacementInput]) -> list[MediaPlacementInput]:
        if len({m.media_id for m in media}) != len(media):
            raise ValueError("같은 사진·영상을 두 번 보낼 수 없습니다.")
        if len({(m.phase, m.sort_order) for m in media}) != len(media):
            raise ValueError("같은 자리(전/후·순서)에 둘을 둘 수 없습니다.")
        return media

    @field_validator("field_values")
    @classmethod
    def _field_values_unique(cls, values: list[FieldValueInput]) -> list[FieldValueInput]:
        if len({v.field_id for v in values}) != len(values):
            raise ValueError("같은 칸을 두 번 보낼 수 없습니다.")
        return values

    def to_input(self) -> RecordInput:
        return RecordInput(
            weight_kg=self.weight_kg, care_note=self.care_note, internal_note=self.internal_note,
            payment_method=self.payment_method, total_amount=self.total_amount,
            items=tuple(RecordItem(menu_id=i.menu_id, amount=i.amount) for i in self.items),
            media=tuple(MediaPlacement(media_id=m.media_id, phase=m.phase, sort_order=m.sort_order)
                        for m in self.media),
            training=self.training.to_entity() if self.training else None,
            field_values=tuple(v.to_entity() for v in self.field_values),
            # 키가 없으면 지금 값을 둔다 — null·[] 은 지우기다(이 키를 모르는 예전 앱이 지우지 않게).
            keep_training="training" not in self.model_fields_set,
            keep_field_values="field_values" not in self.model_fields_set,
        )
