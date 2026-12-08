from __future__ import annotations

from datetime import date

from pydantic import BaseModel, StrictBool

from visit.adapter.inbound.api.schemas.program_input import (
    Baseline,
    ProgramBackground,
    ProgramGoal,
    ProgramName,
)


class CreateProgramRequestSchema(BaseModel):
    """아무것도 보내지 않아도 된다 — 이름 없이 오늘부터, 지난 교육 기록을 잇는다."""

    name: ProgramName = None
    goal: ProgramGoal = None
    background: ProgramBackground = None
    started_on: date | None = None
    baseline: Baseline = []
    attach_past: StrictBool = True
