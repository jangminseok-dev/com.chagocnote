from __future__ import annotations

from abc import ABC, abstractmethod

from visit.app.dtos.delete_program_dto import DeleteProgramCommand


class DeleteProgramUseCase(ABC):
    @abstractmethod
    async def delete_program(self, command: DeleteProgramCommand) -> None: ...
