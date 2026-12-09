from __future__ import annotations

from collections.abc import Callable
from datetime import datetime

from hub.app.dtos.search_events import SearchSourceChanged
from hub.app.ports.customer_directory_port import CustomerDirectoryPort
from hub.app.ports.domain_event_port import DomainEventPort
from visit.app.dtos.create_program_dto import CreateProgramCommand
from visit.app.dtos.program_view_dto import ProgramView
from visit.app.ports.input.create_program_use_case import CreateProgramUseCase
from visit.app.ports.output.training_form_repository import TrainingFormRepository
from visit.app.ports.output.training_program_repository import TrainingProgramRepository
from visit.app.services.program_baseline import check_baseline_refs
from visit.app.services.program_pet import customer_of_pet, pet_of
from visit.app.services.program_reader import describe_program, order_of
from visit.domain.errors import ProgramNotFoundError, ProgramPetPassedAwayError
from visit.domain.services.program_rules import check_can_add, check_program_input
from visit.domain.services.visit_schedule import local_date


class CreateProgramInteractor(CreateProgramUseCase):
    """프로그램을 만든다(무지개다리를 건넌 아이에게는 만들지 않는다). 고객 행(허브 포트)만 잠그고 — 새 행이라 프로그램 행은 잠글 것이 없다 — 지난 교육 부분을 잇는다.

    이은 방문들의 검색 글은 바뀌지 않으므로 방문 쪽 이벤트는 내지 않는다. 프로그램의 글이 검색에 든다.
    """

    def __init__(
        self, programs: TrainingProgramRepository, directory: CustomerDirectoryPort, form: TrainingFormRepository,
        events: DomainEventPort, now: Callable[[], datetime],
    ) -> None:
        self._programs = programs
        self._directory = directory
        self._form = form
        self._events = events
        self._now = now

    async def create_program(self, command: CreateProgramCommand) -> ProgramView:
        ctx = command.ctx
        customer_id = await customer_of_pet(ctx, command.pet_id, self._directory)
        check_program_input(command.name, command.goal, command.background, command.baseline)
        await check_baseline_refs(ctx, command.baseline, self._form)
        await self._directory.lock_family(ctx, customer_id, ())
        # 확인과 잠금 사이에 다른 기기가 아이를 지웠거나 무지개다리로 표시했을 수 있다(둘 다 고객 행을 잡는다)
        # — 잠근 뒤에 다시 본다.
        pet = await pet_of(ctx, command.pet_id, self._directory)
        if pet.customer_id != customer_id:
            raise ProgramNotFoundError("반려동물을 찾을 수 없습니다.")
        if pet.passed_away:
            raise ProgramPetPassedAwayError("쉬는 아이에게는 교육 프로그램을 만들 수 없습니다. 먼저 되돌려 주세요.")
        check_can_add(len(await self._programs.list_for_pet(ctx, command.pet_id)))
        program = await self._programs.create(
            ctx, command.pet_id, customer_id, command.name, command.goal, command.background,
            command.started_on or local_date(self._now(), ctx.timezone), command.baseline, ctx.member_id)
        if command.attach_past:
            past = await self._programs.unlinked_sessions(ctx, command.pet_id)
            if past:
                await self._programs.attach(ctx, program.id, [s.visit_id for s in past])
        await self._events.publish(SearchSourceChanged(ctx=ctx, scope="program", ref_id=program.id))
        order = order_of(program.id, await self._programs.list_for_pet(ctx, command.pet_id))
        sessions = (await self._programs.sessions(ctx, [program.id]))[program.id]
        return await describe_program(ctx, program, order, sessions, self._form)
