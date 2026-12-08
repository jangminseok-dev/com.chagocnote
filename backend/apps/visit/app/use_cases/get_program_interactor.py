from __future__ import annotations

from visit.app.dtos.get_program_dto import GetProgramQuery
from visit.app.dtos.program_view_dto import ProgramView
from visit.app.ports.input.get_program_use_case import GetProgramUseCase
from visit.app.ports.output.training_form_repository import TrainingFormRepository
from visit.app.ports.output.training_program_repository import TrainingProgramRepository
from visit.app.services.program_reader import describe_program, order_of


class GetProgramInteractor(GetProgramUseCase):
    def __init__(self, programs: TrainingProgramRepository, form: TrainingFormRepository) -> None:
        self._programs = programs
        self._form = form

    async def get_program(self, query: GetProgramQuery) -> ProgramView:
        ctx = query.ctx
        program = await self._programs.get(ctx, query.program_id)
        order = order_of(program.id, await self._programs.list_for_pet(ctx, program.pet_id))
        sessions = (await self._programs.sessions(ctx, [program.id]))[program.id]
        return await describe_program(ctx, program, order, sessions, self._form)
