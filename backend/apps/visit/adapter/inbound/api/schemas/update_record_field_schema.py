from __future__ import annotations

from typing import Annotated

from pydantic import BaseModel, Field, StrictBool, StrictInt

from visit.adapter.inbound.api.schemas.add_record_field_schema import FieldName, FieldUnit


class UpdateRecordFieldRequestSchema(BaseModel):
    """종류와 부분은 바꾸지 못한다 — 칸이 없다."""

    label: FieldName
    unit: FieldUnit | None
    report_visible: StrictBool
    position: Annotated[StrictInt, Field(ge=0, le=999)]
