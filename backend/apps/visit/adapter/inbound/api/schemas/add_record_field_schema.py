from __future__ import annotations

from typing import Annotated, Literal

from pydantic import AfterValidator, BaseModel, StrictBool, StringConstraints

from visit.adapter.inbound.api.schemas.text_validators import reject_control_chars

FieldName = Annotated[
    str, StringConstraints(strip_whitespace=True, min_length=1, max_length=30),
    AfterValidator(reject_control_chars),
]
# 단위는 수 칸에만 붙는다(규칙은 도메인이 본다). 빈 글은 단위 없음이다.
FieldUnit = Annotated[
    str, StringConstraints(strip_whitespace=True, max_length=10),
    AfterValidator(reject_control_chars), AfterValidator(lambda v: v or None),
]


class AddRecordFieldRequestSchema(BaseModel):
    section: Literal["grooming", "training"]
    kind: Literal["text", "number", "check"]
    label: FieldName
    unit: FieldUnit | None
    report_visible: StrictBool = False
