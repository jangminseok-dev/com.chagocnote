from __future__ import annotations

from typing import Annotated

from pydantic import AfterValidator, BaseModel, Field, StrictBool, StringConstraints

from visit.adapter.inbound.api.schemas.text_validators import reject_control_chars
from visit.domain.entities.training import FieldSetting

FieldLabel = Annotated[
    str, StringConstraints(strip_whitespace=True, min_length=1, max_length=30),
    AfterValidator(reject_control_chars),
]


class FieldSettingRequestSchema(BaseModel):
    code: Annotated[str, StringConstraints(max_length=20)]
    label: FieldLabel | None   # null 이면 기본 이름
    hidden: StrictBool
    report_visible: StrictBool


class UpdateTrainingFieldsRequestSchema(BaseModel):
    """통째로 바꾼다 — 보내지 않은 칸은 기본값으로 돌아간다. 기본 칸은 아홉이다."""

    fields: Annotated[list[FieldSettingRequestSchema], Field(max_length=9)]

    def to_settings(self) -> tuple[FieldSetting, ...]:
        return tuple(FieldSetting(f.code, f.label, f.hidden, f.report_visible) for f in self.fields)
