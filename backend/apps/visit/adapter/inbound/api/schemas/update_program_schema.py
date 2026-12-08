from __future__ import annotations

from datetime import date

from pydantic import BaseModel, Field, StrictBool, StrictInt

from visit.adapter.inbound.api.schemas.program_input import (
    Baseline,
    EndNote,
    ProgramBackground,
    ProgramGoal,
    ProgramName,
)


class UpdateProgramRequestSchema(BaseModel):
    """통째로 바꾼다 — 끝내고 다시 여는 것도 `ended` 하나로 한다."""

    version: StrictInt = Field(ge=1)
    name: ProgramName
    goal: ProgramGoal
    background: ProgramBackground
    started_on: date
    baseline: Baseline
    ended: StrictBool
    end_note: EndNote = None
