from __future__ import annotations

from typing import Annotated, Literal

from pydantic import AfterValidator, BaseModel, StringConstraints

from visit.adapter.inbound.api.schemas.text_validators import reject_control_chars

OptionLabel = Annotated[
    str, StringConstraints(strip_whitespace=True, min_length=1, max_length=30),
    AfterValidator(reject_control_chars),
]


class AddTrainingOptionRequestSchema(BaseModel):
    list: Literal["activity", "situation"]
    label: OptionLabel
