from __future__ import annotations

from collections.abc import Callable
from dataclasses import replace
from datetime import datetime

from hub.app.dtos.search_events import SearchSourceChanged
from hub.app.ports.customer_directory_port import CustomerDirectoryPort
from hub.app.ports.domain_event_port import DomainEventPort
from visit.app.dtos.program_view_dto import ProgramView
from visit.app.dtos.update_program_dto import UpdateProgramCommand
from visit.app.ports.input.update_program_use_case import UpdateProgramUseCase
from visit.app.ports.output.training_form_repository import TrainingFormRepository
from visit.app.ports.output.training_program_repository import TrainingProgramRepository
from visit.app.services.program_baseline import check_baseline_refs
from visit.app.services.program_reader import describe_program, order_of
from visit.domain.errors import ProgramVersionConflictError
from visit.domain.services.program_rules import check_program_input, ended_state
from visit.domain.services.visit_schedule import local_date


class UpdateProgramInteractor(UpdateProgramUseCase):
    """프로그램을 고친다 — 끝내고 다시 여는 것도 이 하나다(`ended`). 고객 행 → 프로그램 행을 잠그고, 잠근 뒤 읽은
    버전과 견준다. 처음 긴장 정도는 통째로 바꾼다."""

    def __init__(
        self, programs: TrainingProgramRepository, directory: CustomerDirectoryPort, form: TrainingFormRepository,
        events: DomainEventPort, now: Callable[[], datetime],
    ) -> None:
        self._programs = programs
        self._directory = directory
        self._form = form
        self._events = events
        self._now = now

    async def update_program(self, command: UpdateProgramCommand) -> ProgramView:
        ctx = command.ctx
        check_program_input(command.name, command.goal, command.background, command.baseline, command.end_note)
        await check_baseline_refs(ctx, command.baseline, self._form)
        known = await self._programs.get(ctx, command.program_id)
        await self._directory.lock_family(ctx, known.customer_id, ())
        program = await self._programs.lock(ctx, command.program_id)
        if program.version != command.version:
            raise ProgramVersionConflictError("다른 기기가 먼저 프로그램을 바꿨습니다. 다시 불러와 주세요.")
        today = local_date(self._now(), ctx.timezone)
        ended_on, end_note = ended_state(program, command.ended, command.end_note, today)
        saved = await self._programs.save(ctx, replace(
            program, name=command.name, goal=command.goal, background=command.background,
            started_on=command.started_on, ended_on=ended_on, end_note=end_note, baseline=command.baseline,
            version=program.version + 1))
        await self._events.publish(SearchSourceChanged(ctx=ctx, scope="program", ref_id=saved.id))
        order = order_of(saved.id, await self._programs.list_for_pet(ctx, saved.pet_id))
        sessions = (await self._programs.sessions(ctx, [saved.id]))[saved.id]
        return await describe_program(ctx, saved, order, sessions, self._form)
