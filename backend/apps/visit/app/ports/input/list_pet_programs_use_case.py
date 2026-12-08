from __future__ import annotations

from abc import ABC, abstractmethod

from visit.app.dtos.list_pet_programs_dto import ListPetProgramsQuery
from visit.app.dtos.program_view_dto import ProgramListView


class ListPetProgramsUseCase(ABC):
    @abstractmethod
    async def list_pet_programs(self, query: ListPetProgramsQuery) -> ProgramListView: ...
