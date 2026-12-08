from __future__ import annotations

from hub.app.ports.customer_directory_port import CustomerDirectoryPort
from visit.app.dtos.list_pet_programs_dto import ListPetProgramsQuery
from visit.app.dtos.program_view_dto import ProgramListView, ProgramSummaryView
from visit.app.ports.input.list_pet_programs_use_case import ListPetProgramsUseCase
from visit.app.ports.output.training_program_repository import TrainingProgramRepository
from visit.app.services.program_pet import customer_of_pet
from visit.domain.services.training_rules import program_title
from visit.domain.services.visit_schedule import local_date


class ListPetProgramsInteractor(ListPetProgramsUseCase):
    """한 아이의 프로그램 — 진행 중이 앞, 그 안에서 최근에 만든 것부터. 제목의 차례는 ID 순으로 센다."""

    def __init__(self, programs: TrainingProgramRepository, directory: CustomerDirectoryPort) -> None:
        self._programs = programs
        self._directory = directory

    async def list_pet_programs(self, query: ListPetProgramsQuery) -> ProgramListView:
        ctx = query.ctx
        await customer_of_pet(ctx, query.pet_id, self._directory)
        programs = await self._programs.list_for_pet(ctx, query.pet_id)
        sessions = await self._programs.sessions(ctx, [p.id for p in programs])
        summaries = [
            ProgramSummaryView(
                id=p.id, title=program_title(p.name, order), active=p.active, started_on=p.started_on,
                ended_on=p.ended_on, session_count=len(sessions[p.id]),
                last_session_on=local_date(sessions[p.id][-1].starts_at, ctx.timezone) if sessions[p.id] else None)
            for order, p in enumerate(programs, start=1)
        ]
        summaries.sort(key=lambda s: (not s.active, -s.id))
        return ProgramListView(
            programs=tuple(summaries), unlinked_count=len(await self._programs.unlinked_sessions(ctx, query.pet_id)))
