from __future__ import annotations

from pydantic import BaseModel

from visit.app.dtos.get_training_draft_dto import TrainingDraftView


class DraftProgramSchema(BaseModel):
    id: int
    title: str
    next_session_no: int


class TrainingDraftSchema(BaseModel):
    programs: list[DraftProgramSchema]
    program_id: int | None
    goal: str | None
    activity_ids: list[int]
    situation_ids: list[int]

    @classmethod
    def of(cls, view: TrainingDraftView) -> TrainingDraftSchema:
        return cls(
            programs=[DraftProgramSchema(id=p.id, title=p.title, next_session_no=p.next_session_no)
                      for p in view.programs],
            program_id=view.program_id, goal=view.goal, activity_ids=list(view.activity_ids),
            situation_ids=list(view.situation_ids))
