from __future__ import annotations

from visit.app.dtos.get_training_draft_dto import DraftProgramView, GetTrainingDraftQuery, TrainingDraftView
from visit.app.ports.input.get_training_draft_use_case import GetTrainingDraftUseCase
from visit.app.ports.output.training_program_repository import TrainingProgramRepository
from visit.app.ports.output.visit_lookup_repository import VisitLookupRepository
from visit.domain.services.training_rules import program_title


class GetTrainingDraftInteractor(GetTrainingDraftUseCase):
    """교육 부분을 열 때 미리 채울 것(설계 6.2) — 진행 중인 프로그램, 진행 중이 하나면 그것을 고르고 그 지난 회차의
    다음에 할 것·고른 항목을 준다. 진행 중이 둘 이상이면 고르지 않고, 지난 회차는 그 아이의 가장 최근 교육 부분이다.
    이 방문보다 뒤의 회차는 보지 않는다. 잠그지 않는다."""

    def __init__(self, visits: VisitLookupRepository, programs: TrainingProgramRepository) -> None:
        self._visits = visits
        self._programs = programs

    async def get_training_draft(self, query: GetTrainingDraftQuery) -> TrainingDraftView:
        ctx = query.ctx
        visit = await self._visits.get(ctx, query.visit_id)
        if visit.pet_id is None:
            return TrainingDraftView(programs=(), program_id=None, goal=None, activity_ids=(), situation_ids=())

        def earlier(session) -> bool:
            return (session.starts_at, session.visit_id) < (visit.starts_at, visit.id)

        every = await self._programs.list_for_pet(ctx, visit.pet_id)
        active = [(order, p) for order, p in enumerate(every, start=1) if p.active]
        sessions = await self._programs.sessions(ctx, [p.id for _, p in active])
        chosen = active[0][1] if len(active) == 1 else None
        if chosen is not None:
            before = [s for s in sessions[chosen.id] if earlier(s)]
            last = before[-1] if before else None
        else:
            recent = await self._programs.recent_sessions(ctx, visit.pet_id, visit.starts_at, 1)
            last = recent[0] if recent else None
        return TrainingDraftView(
            programs=tuple(
                DraftProgramView(p.id, program_title(p.name, order), sum(1 for s in sessions[p.id] if earlier(s)) + 1)
                for order, p in active),
            program_id=chosen.id if chosen else None,
            goal=last.training.next_plan if last else None,
            activity_ids=last.training.activity_ids if last else (),
            situation_ids=tuple(r.option_id for r in last.training.reactions) if last else (),
        )
