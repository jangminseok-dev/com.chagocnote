from __future__ import annotations

from hub.app.dtos.search_events import SearchSourceChanged
from hub.app.ports.customer_directory_port import CustomerDirectoryPort
from hub.app.ports.domain_event_port import DomainEventPort
from visit.app.dtos.delete_program_dto import DeleteProgramCommand
from visit.app.ports.input.delete_program_use_case import DeleteProgramUseCase
from visit.app.ports.output.training_program_repository import TrainingProgramRepository


class DeleteProgramInteractor(DeleteProgramUseCase):
    """프로그램을 지운다 — 이어진 기록은 남고 이음만 풀린다(FK SET NULL). 고객 행 → 프로그램 행 순서로 잠근다."""

    def __init__(
        self, programs: TrainingProgramRepository, directory: CustomerDirectoryPort, events: DomainEventPort,
    ) -> None:
        self._programs = programs
        self._directory = directory
        self._events = events

    async def delete_program(self, command: DeleteProgramCommand) -> None:
        ctx = command.ctx
        known = await self._programs.get(ctx, command.program_id)
        await self._directory.lock_family(ctx, known.customer_id, ())
        program = await self._programs.lock(ctx, command.program_id)
        await self._programs.delete(ctx, program.id)
        await self._events.publish(SearchSourceChanged(ctx=ctx, scope="program", ref_id=program.id))
