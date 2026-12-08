"""프로그램 상세의 응답 모양 — 만들기·읽기·고치기가 같은 것을 돌려준다. 칸을 하나하나 적는다."""
from __future__ import annotations

from datetime import date

from pydantic import BaseModel

from visit.app.dtos.program_view_dto import ProgramView


class ProgramReactionSchema(BaseModel):
    option_id: int
    label: str
    level: int


class ProgramProgressSchema(BaseModel):
    option_id: int
    label: str
    first: int
    now: int | None


class ProgramSessionSchema(BaseModel):
    visit_id: int
    session_no: int
    date: date
    activities: list[str]
    tension: int | None
    stopped: bool
    note_head: str | None


class ProgramSchema(BaseModel):
    id: int
    pet_id: int
    title: str
    name: str | None
    goal: str | None
    background: str | None
    started_on: date
    ended_on: date | None
    end_note: str | None
    active: bool
    version: int
    baseline: list[ProgramReactionSchema]
    progress: list[ProgramProgressSchema]
    sessions: list[ProgramSessionSchema]

    @classmethod
    def of(cls, view: ProgramView) -> ProgramSchema:
        return cls(
            id=view.id, pet_id=view.pet_id, title=view.title, name=view.name, goal=view.goal,
            background=view.background, started_on=view.started_on, ended_on=view.ended_on, end_note=view.end_note,
            active=view.active, version=view.version,
            baseline=[ProgramReactionSchema(option_id=r.option_id, label=r.label, level=r.level)
                      for r in view.baseline],
            progress=[ProgramProgressSchema(option_id=p.option_id, label=p.label, first=p.first, now=p.now)
                      for p in view.progress],
            sessions=[
                ProgramSessionSchema(
                    visit_id=s.visit_id, session_no=s.session_no, date=s.date, activities=list(s.activities),
                    tension=s.tension, stopped=s.stopped, note_head=s.note_head)
                for s in view.sessions],
        )
