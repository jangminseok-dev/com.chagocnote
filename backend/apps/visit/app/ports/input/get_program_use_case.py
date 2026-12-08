from __future__ import annotations

from abc import ABC, abstractmethod

from visit.app.dtos.get_program_dto import GetProgramQuery
from visit.app.dtos.program_view_dto import ProgramView


class GetProgramUseCase(ABC):
    @abstractmethod
    async def get_program(self, query: GetProgramQuery) -> ProgramView: ...
