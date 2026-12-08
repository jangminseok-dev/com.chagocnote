from __future__ import annotations

from abc import ABC, abstractmethod

from visit.app.dtos.program_view_dto import ProgramView
from visit.app.dtos.update_program_dto import UpdateProgramCommand


class UpdateProgramUseCase(ABC):
    @abstractmethod
    async def update_program(self, command: UpdateProgramCommand) -> ProgramView: ...
