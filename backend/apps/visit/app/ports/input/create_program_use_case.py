from __future__ import annotations

from abc import ABC, abstractmethod

from visit.app.dtos.create_program_dto import CreateProgramCommand
from visit.app.dtos.program_view_dto import ProgramView


class CreateProgramUseCase(ABC):
    @abstractmethod
    async def create_program(self, command: CreateProgramCommand) -> ProgramView: ...
