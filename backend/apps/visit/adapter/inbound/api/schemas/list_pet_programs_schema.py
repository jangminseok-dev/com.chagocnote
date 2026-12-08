from __future__ import annotations

from datetime import date

from pydantic import BaseModel

from visit.app.dtos.program_view_dto import ProgramListView


class ProgramSummarySchema(BaseModel):
    id: int
    title: str
    active: bool
    started_on: date
    ended_on: date | None
    session_count: int
    last_session_on: date | None


class ProgramListSchema(BaseModel):
    programs: list[ProgramSummarySchema]
    unlinked_count: int

    @classmethod
    def of(cls, view: ProgramListView) -> ProgramListSchema:
        return cls(
            programs=[
                ProgramSummarySchema(
                    id=p.id, title=p.title, active=p.active, started_on=p.started_on, ended_on=p.ended_on,
                    session_count=p.session_count, last_session_on=p.last_session_on)
                for p in view.programs],
            unlinked_count=view.unlinked_count)
